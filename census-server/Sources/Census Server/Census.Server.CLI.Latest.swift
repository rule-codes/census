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
            abstract: "State the newest version tag of the upstream of every fork census's inventory holds.",
            discussion: """
                The forks are the repositories of class fork that are not archived and state an upstream: those the \
                database holds, else those census's inventory holds, as --inventory serves them. Each upstream's tags \
                are read with git ls-remote --tags; the newest major.minor.patch, a leading v ignored and pre-releases \
                skipped, is stated as the fork's latest, and what else is stated of the fork stays. With --out the \
                forks are written to that file as a listing that removes none, for `census post --kind placement`; \
                else they are stored in the database. An upstream that cannot be read or has no version tag is said \
                on standard error and its fork is left as it is. One line per fork goes to standard output: \
                repository, upstream, matches and latest; then {"forks":…,"stated":…}.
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
                    let latest: Swift.String
                    do throws(Census.Server.Error) {
                        guard let newest = Census.Repository.Statement.latest(of: try Self.tags(of: Self.remote(upstream))) else {
                            Census.Server.CLI.say("\(fork.repository): \(upstream) has no version tag")
                            continue
                        }
                        latest = newest
                    } catch {
                        Census.Server.CLI.say("\(fork.repository): \(upstream) could not be read: \(error)")
                        continue
                    }
                    stated.append(Self.stating(latest, of: fork))
                    print(
                        JSON.object([
                            ("repository", .string(fork.repository.description)),
                            ("upstream", .string(upstream)),
                            ("matches", fork.statement.matches.map(JSON.string) ?? .null),
                            ("latest", .string(latest)),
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

    public static func stating(_ latest: Swift.String, of fork: Census.Placement) -> Census.Placement {
        var statement = fork.statement
        statement.latest = latest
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
