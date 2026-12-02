import Async_Fanout
public import Census
import Census_Inventory
import Census_Reader
public import Command
public import Command_Schema
import File_System
import JSON
import Time

extension Census.Server.CLI {
    /// `census ingest`: one reading of a fleet, stored as one run.
    public struct Ingest: Swift.Sendable, Command_Schema::Command.`Protocol` {
        public var database: Swift.String
        public var cache: Swift.String
        public var root: Swift.String
        public var tables: Swift.String
        public var control: Swift.String
        public var accounts: [Swift.String]
        public var roster: Swift.String
        public var repositories: [Swift.String]
        public var remote: Swift.String
        public var exclude: [Swift.String]
        public var name: Swift.String
        public var scratch: Swift.String
        public var jobs: Swift.Int

        public init(
            database: Swift.String = "",
            cache: Swift.String = "",
            root: Swift.String = "",
            tables: Swift.String = "",
            control: Swift.String = "",
            accounts: [Swift.String] = [],
            roster: Swift.String = "",
            repositories: [Swift.String] = [],
            remote: Swift.String = "https://github.com/",
            exclude: [Swift.String] = [],
            name: Swift.String = "",
            scratch: Swift.String = "",
            jobs: Swift.Int = 4
        ) {
            self.database = database
            self.cache = cache
            self.root = root
            self.tables = tables
            self.control = control
            self.accounts = accounts
            self.roster = roster
            self.repositories = repositories
            self.remote = remote
            self.exclude = exclude
            self.name = name
            self.scratch = scratch
            self.jobs = jobs
        }
    }
}

extension Census.Server.CLI.Ingest {
    public static var configuration: Command_Schema::Command.Configuration {
        .init(
            name: "ingest",
            abstract: "Read a fleet and store what was read as one run.",
            discussion: """
                The fleet is read from exactly one of three places. --cache reads the fleet at its pushed heads: the \
                fleet that --control governs, with every --account, or a roster, is fetched into the cache as \
                census fetch does, and the cache is read. --root reads a directory of checkouts as they are, for a machine that holds clones \
                already; nothing in them is written. --tables reads a run written earlier as the sixteen JSON tables. \
                Whichever it is, the reading is stored only when every repository in it was clean: one with \
                uncommitted changes fails the command and nothing is stored. Sources are read by syntax alone and \
                manifests are evaluated with swift package dump-package in --scratch. The run's instant is the \
                clock's when the command starts. One line goes to standard output: the run's number, how many \
                revisions were stored, and how many were known already and only joined the run.
                """
        )
    }

    public static var schema: Command_Schema::Command.Schema.Definition<Self> {
        .init {
            Command_Schema::Command.Option(
                \.database,
                name: .long(.literal("database")),
                placeholder: "url-or-file",
                help: .init(
                    abstract: "postgres://user@host:port/database, with the password in POSTGRES_PASSWORD, or the path of a SQLite file."
                ),
                environment: "CENSUS_DATABASE"
            )
            Command_Schema::Command.Option(
                \.cache,
                name: .long(.literal("cache")),
                placeholder: "directory",
                help: .init(abstract: "Read the roster at its pushed heads, fetched into this directory of clones.")
            )
            Command_Schema::Command.Option(
                \.root,
                name: .long(.literal("root")),
                placeholder: "directory",
                help: .init(abstract: "Read the checkouts under this directory as they are.")
            )
            Command_Schema::Command.Option(
                \.tables,
                name: .long(.literal("tables")),
                placeholder: "directory",
                help: .init(abstract: "Read a run written earlier as JSON tables in this directory.")
            )
            Command_Schema::Command.Option(
                \.control,
                name: .long(.literal("control")),
                placeholder: "organization",
                help: .init(abstract: "With --cache: the fleet is this organization's repositories, and those of the organizations its .github repository says it governs.")
            )
            Command_Schema::Command.Option.Many(
                \.accounts,
                name: .long(.literal("account")),
                placeholder: "login",
                help: .init(abstract: "With --control: a personal account whose repositories join the fleet; repeatable.")
            )
            Command_Schema::Command.Option(
                \.roster,
                name: .long(.literal("roster")),
                placeholder: "file",
                help: .init(abstract: "With --cache: a file of owner/name lines.")
            )
            Command_Schema::Command.Option(
                \.remote,
                name: .long(.literal("remote")),
                placeholder: "prefix",
                help: .init(abstract: "With --cache: what a remote is spelled with before owner/name.git.")
            )
            Command_Schema::Command.Option.Many(
                \.exclude,
                name: .long(.literal("exclude")),
                placeholder: "path-prefix",
                help: .init(abstract: "With --root: a directory, relative to the root, that is not walked; repeatable.")
            )
            Command_Schema::Command.Option(
                \.name,
                name: .long(.literal("name")),
                placeholder: "name",
                help: .init(abstract: "What the run is called; the instant's seconds since the Unix epoch unless given.")
            )
            Command_Schema::Command.Option(
                \.scratch,
                name: .long(.literal("scratch")),
                placeholder: "directory",
                help: .init(abstract: "Where manifests are evaluated; a directory under TMPDIR unless given.")
            )
            Command_Schema::Command.Option(
                \.jobs,
                name: .long(.literal("jobs")),
                placeholder: "count",
                help: .init(abstract: "How many repositories are fetched, manifests evaluated and files parsed at once.")
            )
            Command_Schema::Command.Positional.Many(
                \.repositories,
                name: "repositories",
                placeholder: "owner/name",
                help: .init(abstract: "With --cache: repositories of the roster, besides those the file lists.")
            )
        }
    }

    public mutating func validate() throws(Command_Schema::Command.Error) {
        guard !database.isEmpty else { throw .validationFailed(reason: "ingest needs --database, or CENSUS_DATABASE") }
        guard [cache, root, tables].count(where: { !$0.isEmpty }) == 1 else {
            throw .validationFailed(reason: "ingest reads exactly one of --cache, --root and --tables")
        }
        let named = !control.isEmpty || !roster.isEmpty || !repositories.isEmpty
        guard named == !cache.isEmpty else {
            throw .validationFailed(reason: "a fleet, by --control, --roster or owner/name arguments, goes with --cache and only with it")
        }
        guard accounts.isEmpty || !control.isEmpty else { throw .validationFailed(reason: "--account goes with --control") }
        guard exclude.isEmpty || !root.isEmpty else { throw .validationFailed(reason: "--exclude goes with --root") }
    }

    /// The source the options name, with its directories resolved.
    func source() async throws(Census.Server.Error) -> Census.Server.Source {
        if !cache.isEmpty {
            let directory = try Census.Server.CLI.directory(cache, option: "--cache", creating: true)
            let heads = Census.Reader.Cache(directory: directory, remote: remote)
            let roster = try await Census.Server.CLI.roster(
                control: control,
                accounts: accounts,
                names: repositories,
                file: roster,
                cache: heads,
                jobs: jobs
            )
            return .heads(heads, roster)
        }
        if !root.isEmpty {
            return .checkouts(root: try Census.Server.CLI.directory(root, option: "--root"), excluded: exclude)
        }
        return .tables(try Census.Server.CLI.directory(tables, option: "--tables"))
    }

    public mutating func run() async throws(Command_Schema::Command.Error) {
        do throws(Census.Server.Error) {
            Census.Server.CLI.quiet()
            let now = Census.Server.Clock.now()
            let source = try await source()
            let session = try await Census.Server.CLI.session(database)
            let ingestion: Census.Run.Ingestion
            do throws(Census.Server.Error) {
                let reading = try await source.reading(
                    name: name.isEmpty ? "\(now.secondsSinceUnixEpoch)" : name,
                    at: now,
                    scratch: scratch.isEmpty ? Census.Server.CLI.scratch(at: now.secondsSinceUnixEpoch) : scratch,
                    fanout: .init(jobs: jobs),
                    progress: Census.Server.CLI.say
                )
                Census.Server.CLI.say("read \(reading.revisions.count) repositories; ingesting")
                ingestion = try await session.ingest(reading)
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            print(JSON(ingestion).serialize())
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
