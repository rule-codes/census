import Async_Fanout
public import Census
import Census_Reader
public import Command
public import Command_Schema
import JSON

extension Census.Server.CLI {
    /// `census fetch`: a cache of plain shallow clones brought to the pushed heads of a roster.
    public struct Fetch: Swift.Sendable, Command_Schema::Command.`Protocol` {
        public var cache: Swift.String
        public var control: Swift.String
        public var accounts: [Swift.String]
        public var roster: Swift.String
        public var repositories: [Swift.String]
        public var remote: Swift.String
        public var jobs: Swift.Int

        public init(
            cache: Swift.String = "",
            control: Swift.String = "",
            accounts: [Swift.String] = [],
            roster: Swift.String = "",
            repositories: [Swift.String] = [],
            remote: Swift.String = "https://github.com/",
            jobs: Swift.Int = 4
        ) {
            self.cache = cache
            self.control = control
            self.accounts = accounts
            self.roster = roster
            self.repositories = repositories
            self.remote = remote
            self.jobs = jobs
        }
    }
}

extension Census.Server.CLI.Fetch {
    public static var configuration: Command_Schema::Command.Configuration {
        .init(
            name: "fetch",
            abstract: "Bring a cache of shallow clones to the pushed heads of a fleet's repositories.",
            discussion: """
                The fleet is what --control governs: the control organization itself, and the organizations its \
                .github repository's metadata names under governs:, each listed over GitHub's API, with the repositories \
                of every --account; archived repositories are left out. One organization that holds the whole fleet \
                needs no governs: list. The token is GH_TOKEN, or else what \
                gh auth token prints. A --roster file and owner/name arguments add repositories, or name the fleet \
                alone without --control. Each repository of the roster is cloned into <cache>/<owner>/<name> at depth 1 when it has no clone \
                there, and otherwise fetched and fast-forwarded on the branch it was cloned at. Nothing outside the \
                cache is written. One line per repository goes to standard output: repository, head, and change, \
                which is cloned, forwarded or unchanged. A repository that cannot be fetched fails the command, \
                after every repository was tried.
                """
        )
    }

    public static var schema: Command_Schema::Command.Schema.Definition<Self> {
        .init {
            Command_Schema::Command.Option(
                \.cache,
                name: .long(.literal("cache")),
                placeholder: "directory",
                help: .init(abstract: "The directory the clones are kept in; created when missing.")
            )
            Command_Schema::Command.Option(
                \.control,
                name: .long(.literal("control")),
                placeholder: "organization",
                help: .init(abstract: "The control organization: the fleet is its repositories, and those of the organizations its .github repository says it governs.")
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
                help: .init(abstract: "A file of owner/name lines; an empty line and one that starts with # name nothing.")
            )
            Command_Schema::Command.Option(
                \.remote,
                name: .long(.literal("remote")),
                placeholder: "prefix",
                help: .init(abstract: "What a remote is spelled with before owner/name.git; https://github.com/ unless given.")
            )
            Command_Schema::Command.Option(
                \.jobs,
                name: .long(.literal("jobs")),
                placeholder: "count",
                help: .init(abstract: "How many repositories are fetched at once.")
            )
            Command_Schema::Command.Positional.Many(
                \.repositories,
                name: "repositories",
                placeholder: "owner/name",
                help: .init(abstract: "Repositories of the roster, besides those the file lists.")
            )
        }
    }

    public mutating func validate() throws(Command_Schema::Command.Error) {
        guard !cache.isEmpty else { throw .validationFailed(reason: "fetch needs --cache") }
        guard !control.isEmpty || !roster.isEmpty || !repositories.isEmpty else {
            throw .validationFailed(reason: "fetch needs a fleet: --control, --roster, or owner/name arguments")
        }
        guard accounts.isEmpty || !control.isEmpty else { throw .validationFailed(reason: "--account goes with --control") }
    }

    public mutating func run() async throws(Command_Schema::Command.Error) {
        do throws(Census.Server.Error) {
            Census.Server.CLI.quiet()
            let directory = try Census.Server.CLI.directory(cache, option: "--cache", creating: true)
            let cache = Census.Reader.Cache(directory: directory, remote: remote)
            let roster = try await Census.Server.CLI.roster(
                control: control,
                accounts: accounts,
                names: repositories,
                file: roster,
                cache: cache,
                jobs: jobs
            )
            let fetched: [Census.Reader.Cache.Fetched]
            do throws(Census.Reader.Error) {
                fetched = try await cache.fetch(roster, fanout: .init(jobs: jobs), progress: Census.Server.CLI.say)
            } catch {
                throw .reader(error)
            }
            for repository in fetched { print(JSON(repository).serialize()) }
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
