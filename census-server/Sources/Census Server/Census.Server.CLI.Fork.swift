import Cardinal
public import Census
import Census_Inventory
public import Command
import GitHub
import HTTP
import HTTP_Client
import HTTP_Client_Network
import JSON
import Tagged

extension Census.Server.CLI {
    public struct Fork: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var inventory: Swift.String
        public var out: Swift.String
        public var repository: Swift.String
        public var readme: Swift.String
        /// How many tests of the upstream the fork's test run ran; -1 states no count.
        public var tests: Swift.Int
        /// How many of them passed; -1 states no count.
        public var passing: Swift.Int

        public init(
            database: Swift.String = "",
            inventory: Swift.String = "",
            out: Swift.String = "",
            repository: Swift.String = "",
            readme: Swift.String = "",
            tests: Swift.Int = -1,
            passing: Swift.Int = -1
        ) {
            self.database = database
            self.inventory = inventory
            self.out = out
            self.repository = repository
            self.readme = readme
            self.tests = tests
            self.passing = passing
        }
    }
}

extension Census.Server.CLI.Fork {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "fork",
            abstract: "State what a fork's test run and README say of it: the upstream's tests, how many pass, and the accepted differences.",
            discussion: """
                The fork is the repository --repository names, of class fork, as the database holds it, else as \
                census's inventory holds it, as --inventory serves it. --tests and --passing are the counts of the \
                fork's latest test run: how many tests of its upstream ran, and how many passed. --readme is the fork's \
                README as a file: each item of the list under its heading "What differs …" or "Accepted differences" \
                is one accepted difference; a README without that heading states none, and what was stated stays. What \
                else is stated of the fork stays. With --out the fork is written to that file as a listing that \
                removes none, for `census post --kind placement`; else it is stored in the database. One line goes to \
                standard output: repository, upstream-tests, upstream-passing and differences, as far as they are held.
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
            Command::Command.Option(\.out, name: .long(.literal("out")), placeholder: "file", help: .init(abstract: "Write the fork to this file instead of storing it."))
            Command::Command.Option(\.repository, name: .long(.literal("repository")), placeholder: "owner/name", help: .init(abstract: "The fork."))
            Command::Command.Option(\.readme, name: .long(.literal("readme")), placeholder: "file", help: .init(abstract: "The fork's README, for its accepted differences."))
            Command::Command.Option(\.tests, name: .long(.literal("tests")), placeholder: "count", help: .init(abstract: "How many tests of the upstream the fork's latest test run ran."))
            Command::Command.Option(\.passing, name: .long(.literal("passing")), placeholder: "count", help: .init(abstract: "How many of them passed."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        if inventory.isEmpty { inventory = Census.Server.CLI.site("repositories/placement.json") }
        guard GitHub.Repository.Slug(repository) != nil else { throw .validationFailed(reason: "fork needs --repository owner/name") }
        guard !out.isEmpty || !database.isEmpty else { throw .validationFailed(reason: "fork needs --out, or --database or CENSUS_DATABASE") }
        guard !database.isEmpty || !inventory.isEmpty else { throw .validationFailed(reason: "fork needs --database, --inventory or CENSUS_SITE") }
        guard (tests < 0) == (passing < 0) else { throw .validationFailed(reason: "fork needs --tests and --passing together") }
        guard passing <= tests else { throw .validationFailed(reason: "--passing is at most --tests") }
        guard tests >= 0 || !readme.isEmpty else { throw .validationFailed(reason: "fork needs --tests with --passing, or --readme") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let text: Swift.String? =
                readme.isEmpty ? nil : Swift.String(decoding: try await Census.Server.CLI.Read.bytes(of: readme, option: "--readme"), as: Swift.UTF8.self)
            let session: Census.Server.Session? = database.isEmpty ? nil : try await Census.Server.CLI.session(database)
            do throws(Census.Server.Error) {
                let held: [Census.Placement] =
                    if let session {
                        try await session.placements()
                    } else {
                        try await Census.Server.Placement.held(from: inventory, http: HTTP.Client.network(limit: 33_554_432, timeout: .seconds(120)))
                    }
                guard let fork = Self.fork(repository, among: held) else {
                    throw Census.Server.Error.configuration("census's inventory holds no fork \(repository)")
                }
                let stated = Self.stating(tests: tests, passing: passing, readme: text, of: fork)
                let listing = Census.Placement.Listing(owners: [stated.repository.owner], placements: [stated], at: Census.Server.Clock.now(), complete: false)
                if out.isEmpty, let session {
                    _ = try await session.place(listing)
                } else {
                    try await Census.Server.CLI.Read.write(Swift.Array(JSON(listing).serialize().utf8), to: out)
                }
                var line: [(Swift.String, JSON)] = [("repository", .string(stated.repository.description))]
                if let proof = stated.statement.proof {
                    line.append(("upstream-tests", .number(Swift.Int(clamping: proof.tests))))
                    line.append(("upstream-passing", .number(Swift.Int(clamping: proof.passing))))
                }
                if let differences = stated.statement.differences { line.append(("differences", .array(differences.map(JSON.string)))) }
                print(JSON.object(line).serialize())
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

extension Census.Server.CLI.Fork {
    /// The fork `repository` names among `held`, as GitHub compares names; none when it is not held or is no fork.
    public static func fork(_ repository: Swift.String, among held: [Census.Placement]) -> Census.Placement? {
        held.first { $0.statement.class == .fork && $0.repository.description.lowercased() == repository.lowercased() }
    }

    /// `fork` with the counts of its test run, unless one is negative, and the accepted differences `readme` lists,
    /// unless it lists none; what else is stated of it stays.
    public static func stating(tests: Swift.Int, passing: Swift.Int, readme: Swift.String?, of fork: Census.Placement) -> Census.Placement {
        var statement = fork.statement
        if let ran = Swift.UInt(exactly: tests), let passed = Swift.UInt(exactly: passing),
            let proof = Census.Repository.Statement.Proof(tests: Cardinal(ran), passing: Cardinal(passed))
        {
            statement.proof = proof
        }
        if let differences = readme.flatMap(Census.Repository.Statement.differences(readme:)) { statement.differences = differences }
        return .init(repository: fork.repository, visibility: fork.visibility, archived: fork.archived, description: fork.description, statement: statement)
    }
}
