public import Census
public import Command
public import Command_Schema

extension Census.Server {
    /// The `census` command: one subcommand per thing it does, and nothing else. Every subcommand writes what it
    /// answers to standard output, one JSON object per line, and what it has to say about it to standard error.
    public enum CLI: Swift.Sendable, Command_Schema::Command.`Protocol` {
        case fetch(Fetch)
        case ingest(Ingest)
        case read(Read)
        case findings(Findings)
        case worklist(Worklist)
        case kinds(Kinds)
        case runs(Runs)
        case tally(Tally)

        public static var configuration: Command_Schema::Command.Configuration {
            .init(
                name: "census",
                abstract: "Read a fleet of Swift packages into a database, and ask the fleet rules of it."
            )
        }

        public static var schema: Command_Schema::Command.Schema.Definition<Self> {
            .init {
                Command_Schema::Command.Subcommand.Group {
                    Command_Schema::Command.Subcommand.Case(
                        "fetch",
                        help: .init(abstract: "Bring a cache of shallow clones to the pushed heads of a roster of repositories."),
                        initial: { .init() },
                        map: Self.fetch
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "ingest",
                        help: .init(abstract: "Read a fleet and store what was read as one run."),
                        initial: { .init() },
                        map: Self.ingest
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "read",
                        help: .init(abstract: "Read the repositories a census does not hold at their pushed heads, and write them as documents."),
                        initial: { .init() },
                        map: Self.read
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "findings",
                        help: .init(abstract: "Print what the fleet rules find in a run."),
                        initial: { .init() },
                        map: Self.findings
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "worklist",
                        help: .init(abstract: "Print what there is to do in a run: its findings, package by package, each with its action."),
                        initial: { .init() },
                        map: Self.worklist
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "kinds",
                        help: .init(abstract: "Print the kind packages of a run and where each stands."),
                        initial: { .init() },
                        map: Self.kinds
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "runs",
                        help: .init(abstract: "Print the runs stored, oldest first."),
                        initial: { .init() },
                        map: Self.runs
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "tally",
                        help: .init(abstract: "Print how many rows each table holds."),
                        initial: { .init() },
                        map: Self.tally
                    )
                }
            }
        }

        public mutating func run() async throws(Command_Schema::Command.Error) {
            switch self {
            case .fetch(var command):
                try await command.run()
                self = .fetch(command)

            case .ingest(var command):
                try await command.run()
                self = .ingest(command)

            case .read(var command):
                try await command.run()
                self = .read(command)

            case .findings(var command):
                try await command.run()
                self = .findings(command)

            case .worklist(var command):
                try await command.run()
                self = .worklist(command)

            case .kinds(var command):
                try await command.run()
                self = .kinds(command)

            case .runs(var command):
                try await command.run()
                self = .runs(command)

            case .tally(var command):
                try await command.run()
                self = .tally(command)
            }
        }
    }
}
