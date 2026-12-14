public import Census
import Census_Inventory
public import Command
import Git
import GitHub
import HTTP
import HTTP_Client
import HTTP_Client_Network
import JSON
import Tagged
public import Time

extension Census.Server.CLI {
    public struct Latest: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var inventory: Swift.String
        public var out: Swift.String

        public init(
            database: Swift.String = "",
            inventory: Swift.String = "",
            out: Swift.String = ""
        ) {
            self.database = database
            self.inventory = inventory
            self.out = out
        }
    }
}

extension Census.Server.CLI.Latest {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "latest",
            abstract: "State the newest version tag of the upstream of every fork census's inventory holds, and the fork's tags on its history.",
            discussion: """
                The forks are the repositories of class fork that are not archived and state an upstream: those the \
                database holds, else those census's inventory holds, as --inventory serves them. Each upstream's tags \
                are read with git ls-remote --tags; the newest major.minor.patch, a leading v ignored and pre-releases \
                skipped, is stated as the fork's latest. The fork's tags are read the same way; when it has any, the \
                upstream's branches and tags are fetched into a scratch bare repository without trees, and each tag of \
                the fork whose commit, annotated tags peeled, is in that history is stated as tagged: such a tag gives \
                the upstream's code under the fork's name. What else is stated of the fork stays. With --out the \
                forks are written to that file as a listing that removes none, for `census post --kind placement`; \
                else they are stored in the database. An upstream that cannot be read or has no version tag is said \
                on standard error and that fact of its fork is left as it is. One line per fork goes to standard \
                output: repository, upstream, matches, latest and tagged; then {"forks":…,"stated":…}.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.database,
                name: .long(.literal("database")),
                placeholder: "url-or-file",
                help: .init(abstract: "postgres://user@host:port/database, with the password in POSTGRES_PASSWORD, or the path of a SQLite file."),
                environment: "CENSUS_DATABASE"
            )
            Command::Command.Option(\.inventory, name: .long(.literal("inventory")), placeholder: "url", help: .init(abstract: "Where census's inventory names its forks, when no database is named; <CENSUS_SITE>/repositories/placement.json when not given."))
            Command::Command.Option(\.out, name: .long(.literal("out")), placeholder: "file", help: .init(abstract: "Write the forks to this file instead of storing them."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        if inventory.isEmpty { inventory = Census.Server.CLI.site("repositories/placement.json") }
        guard !out.isEmpty || !database.isEmpty else { throw .validationFailed(reason: "latest needs --out, or --database or CENSUS_DATABASE") }
        guard !database.isEmpty || !inventory.isEmpty else { throw .validationFailed(reason: "latest needs --database, --inventory or CENSUS_SITE") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let session: Census.Server.Session? = database.isEmpty ? nil : try await Census.Server.CLI.session(database)
            do throws(Census.Server.Error) {
                let held: [Census.Placement] =
                    if let session {
                        try await session.placements()
                    } else {
                        try await Census.Server.Placement.held(from: inventory, http: HTTP.Client.network(limit: 33_554_432, timeout: .seconds(120)))
                    }
                let forks = Self.forks(held)
                var stated: [Census.Placement] = []
                for (fork, upstream) in forks {
                    var latest: Swift.String?
                    do throws(Census.Server.Error) {
                        latest = Census.Repository.Statement.latest(of: try Self.tags(of: Self.remote(upstream)))
                        if latest == nil { Census.Server.CLI.say("\(fork.repository): \(upstream) has no version tag") }
                    } catch {
                        Census.Server.CLI.say("\(fork.repository): \(upstream) could not be read: \(error)")
                    }
                    var tagged: [Swift.String]?
                    do throws(Census.Server.Error) {
                        tagged = try Self.tagged(fork: Self.remote(fork.repository.description), upstream: Self.remote(upstream))
                    } catch {
                        Census.Server.CLI.say("\(fork.repository): its tags on \(upstream) could not be read: \(error)")
                    }
                    guard latest != nil || tagged != nil else { continue }
                    stated.append(Self.stating(latest, tagged: tagged, of: fork))
                    print(
                        JSON.object([
                            ("repository", .string(fork.repository.description)),
                            ("upstream", .string(upstream)),
                            ("matches", fork.statement.matches.map(JSON.string) ?? .null),
                            ("latest", latest.map(JSON.string) ?? .null),
                            ("tagged", tagged.map { .array($0.map(JSON.string)) } ?? .null),
                        ]).serialize()
                    )
                }
                if let listing = Self.listing(stated, at: Census.Server.Clock.now()) {
                    if out.isEmpty, let session {
                        _ = try await session.place(listing)
                    } else {
                        try await Census.Server.CLI.Read.write(Swift.Array(JSON(listing).serialize().utf8), to: out)
                    }
                }
                print(JSON.object([("forks", .number(forks.count)), ("stated", .number(stated.count))]).serialize())
            } catch {
                await session?.close()
                throw error
            }
            await session?.close()
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}

extension Census.Server.CLI.Latest {
    public static func forks(_ held: [Census.Placement]) -> [(fork: Census.Placement, upstream: Swift.String)] {
        held.compactMap { placement in
            guard placement.statement.class == .fork, !placement.archived, let upstream = placement.statement.upstream else { return nil }
            return (placement, upstream)
        }
    }

    public static func stating(_ latest: Swift.String?, tagged: [Swift.String]? = nil, of fork: Census.Placement) -> Census.Placement {
        var statement = fork.statement
        if let latest { statement.latest = latest }
        if let tagged { statement.tagged = tagged }
        return .init(repository: fork.repository, visibility: fork.visibility, archived: fork.archived, description: fork.description, statement: statement)
    }

    public static func remote(_ upstream: Swift.String) -> Swift.String {
        upstream.contains("://") ? upstream : "https://github.com/" + upstream
    }

    public static func listing(_ stated: [Census.Placement], at: Time.Instant) -> Census.Placement.Listing? {
        guard !stated.isEmpty else { return nil }
        var owners: [GitHub.Owner.Login] = []
        for placement in stated where !owners.contains(where: { $0.underlying.lowercased() == placement.repository.owner.underlying.lowercased() }) {
            owners.append(placement.repository.owner)
        }
        return .init(owners: owners, placements: stated, at: at, complete: false)
    }

    static func tags(of remote: Swift.String) throws(Census.Server.Error) -> [Swift.String] {
        let output = try Census.Server.CLI.Interface.spawn("git", ["ls-remote", "--tags", remote], in: nil, seconds: 120)
        let records: [Git.Ref.Advertisement]
        do throws(Git.Ref.Advertisement.Error) {
            records = try Git.Ref.Advertisement.parse(output)
        } catch {
            throw .configuration("git ls-remote --tags \(remote) wrote what is no list of refs: \(error)")
        }
        let prefix = "refs/tags/"
        return records.filter { !$0.isPeeled && $0.name.description.hasPrefix(prefix) }.map { Swift.String($0.name.description.dropFirst(prefix.count)) }
    }
}

extension Census.Server.CLI.Latest {
    /// The tags of `fork` whose commit is in the history of `upstream`, each as its name and its commit; empty when
    /// the fork holds no tag. The upstream is fetched, without trees, only when the fork holds a tag.
    public static func tagged(fork: Swift.String, upstream: Swift.String) throws(Census.Server.Error) -> [Swift.String] {
        let advertised = try Census.Server.CLI.Interface.spawn("git", ["ls-remote", "--tags", fork], in: nil, seconds: 120)
        guard !(try Self.commits(advertised)).isEmpty else { return [] }
        let made = try Census.Server.CLI.Interface.spawn("mktemp", ["-d"], in: nil, seconds: 10)
        let work = Swift.String(decoding: made, as: Swift.UTF8.self).filter { !$0.isNewline }
        defer { _ = try? Census.Server.CLI.Interface.spawn("rm", ["-rf", work], in: nil, seconds: 60) }
        _ = try Census.Server.CLI.Interface.spawn("git", ["init", "--bare", "--quiet", work], in: nil, seconds: 60)
        let refs = ["+refs/heads/*:refs/upstream/heads/*", "+refs/tags/*:refs/upstream/tags/*"]
        let fetch = ["-C", work, "fetch", "--quiet", "--no-tags", "--filter=tree:0", upstream] + refs
        _ = try Census.Server.CLI.Interface.spawn("git", fetch, in: nil, seconds: 1200)
        let listed = try Census.Server.CLI.Interface.spawn("git", ["-C", work, "rev-list", "--glob=refs/upstream"], in: nil, seconds: 600)
        let history = Swift.Set(Swift.String(decoding: listed, as: Swift.UTF8.self).split(separator: "\n").map(Swift.String.init))
        return try Self.tagged(advertised, history: history)
    }

    /// The tags `git ls-remote --tags` advertised whose commit, annotated tags peeled, `history` holds, each as its
    /// name and its commit, by name.
    public static func tagged(_ advertised: [Swift.UInt8], history: Swift.Set<Swift.String>) throws(Census.Server.Error) -> [Swift.String] {
        try Self.commits(advertised).filter { history.contains($0.commit) }.map { "\($0.name) \($0.commit)" }
    }

    static func commits(_ advertised: [Swift.UInt8]) throws(Census.Server.Error) -> [(name: Swift.String, commit: Swift.String)] {
        let records: [Git.Ref.Advertisement]
        do throws(Git.Ref.Advertisement.Error) {
            records = try Git.Ref.Advertisement.parse(advertised)
        } catch {
            throw .configuration("git ls-remote --tags wrote what is no list of refs: \(error)")
        }
        let prefix = "refs/tags/"
        var commits: [Swift.String: Swift.String] = [:]
        for record in records where record.name.description.hasPrefix(prefix) {
            let name = Swift.String(record.name.description.dropFirst(prefix.count))
            if record.isPeeled || commits[name] == nil { commits[name] = record.object.description }
        }
        return commits.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
}
