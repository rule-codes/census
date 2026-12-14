public import Census
public import Command

extension Census.Server {
    public enum CLI: Swift.Sendable, Command::Command.`Protocol` {
        case fetch(Fetch)
        case ingest(Ingest)
        case read(Read)
        case findings(Findings)
        case worklist(Worklist)
        case kinds(Kinds)
        case burden(Burden)
        case namesakes(Namesakes)
        case roles(Roles)
        case interface(Interface)
        case report(Report)
        case shapes(Shapes)
        case runs(Runs)
        case tally(Tally)
        case record(Record)
        case post(Post)
        case place(Place)
        case latest(Latest)
        case fork(Fork)
        case settings(Settings)

        public static var configuration: Command::Command.Configuration {
            .init(
                name: "census",
                abstract: "Read a fleet of Swift packages into a database, and ask the fleet rules of it."
            )
        }

        public static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Subcommand.Group {
                    Command::Command.Subcommand.Case(
                        "fetch",
                        help: .init(abstract: "Bring a cache of shallow clones to the pushed heads of a roster of repositories."),
                        initial: { .init() },
                        map: Self.fetch
                    )
                    Command::Command.Subcommand.Case(
                        "ingest",
                        help: .init(abstract: "Read a fleet and store what was read as one run."),
                        initial: { .init() },
                        map: Self.ingest
                    )
                    Command::Command.Subcommand.Case(
                        "read",
                        help: .init(abstract: "Read the repositories a census does not hold at their pushed heads, and write them as documents."),
                        initial: { .init() },
                        map: Self.read
                    )
                    Command::Command.Subcommand.Case(
                        "findings",
                        help: .init(abstract: "Print what the fleet rules find in a run."),
                        initial: { .init() },
                        map: Self.findings
                    )
                    Command::Command.Subcommand.Case(
                        "worklist",
                        help: .init(abstract: "Print what there is to do in a run: its findings, package by package, each with its action."),
                        initial: { .init() },
                        map: Self.worklist
                    )
                    Command::Command.Subcommand.Case(
                        "kinds",
                        help: .init(abstract: "Print the kind packages of a run and where each stands."),
                        initial: { .init() },
                        map: Self.kinds
                    )
                    Command::Command.Subcommand.Case(
                        "burden",
                        help: .init(abstract: "Print what each library of a run makes its users resolve and not build."),
                        initial: { .init() },
                        map: Self.burden
                    )
                    Command::Command.Subcommand.Case(
                        "namesakes",
                        help: .init(abstract: "Print each type named for an atom that its package does not take."),
                        initial: { .init() },
                        map: Self.namesakes
                    )
                    Command::Command.Subcommand.Case(
                        "roles",
                        help: .init(abstract: "Print which library plays each role, and who else declares its name."),
                        initial: { .init() },
                        map: Self.roles
                    )
                    Command::Command.Subcommand.Case(
                        "shapes",
                        help: .init(abstract: "Print the shapes that types of different repositories share under different names."),
                        initial: { .init() },
                        map: Self.shapes
                    )
                    Command::Command.Subcommand.Case(
                        "runs",
                        help: .init(abstract: "Print the runs stored, oldest first."),
                        initial: { .init() },
                        map: Self.runs
                    )
                    Command::Command.Subcommand.Case(
                        "record",
                        help: .init(abstract: "Write the record of a sweep and its platform's state from what its jobs left behind."),
                        initial: { .init() },
                        map: Self.record
                    )
                    Command::Command.Subcommand.Case(
                        "post",
                        help: .init(abstract: "Send sweep records or reader documents to a census, each signed with its secret."),
                        initial: { .init() },
                        map: Self.post
                    )
                    Command::Command.Subcommand.Case(
                        "place",
                        help: .init(abstract: "List where every repository of the owners a control organization names is held."),
                        initial: { .init() },
                        map: Self.place
                    )
                    Command::Command.Subcommand.Case(
                        "latest",
                        help: .init(abstract: "State the newest version tag of the upstream of every fork census's inventory holds."),
                        initial: { .init() },
                        map: Self.latest
                    )
                    Command::Command.Subcommand.Case(
                        "fork",
                        help: .init(abstract: "State what a fork's test run and README say of it: the upstream's tests, how many pass, and the accepted differences."),
                        initial: { .init() },
                        map: Self.fork
                    )
                    Command::Command.Subcommand.Case(
                        "settings",
                        help: .init(abstract: "Read back from GitHub the settings of one slice of a sweep's repositories, as the lines of the check settings."),
                        initial: { .init() },
                        map: Self.settings
                    )
                    Command::Command.Subcommand.Case(
                        "interface",
                        help: .init(abstract: "Write the public interface of a checkout, read from the symbol graph the compiler writes."),
                        initial: { .init() },
                        map: Self.interface
                    )
                    Command::Command.Subcommand.Case(
                        "report",
                        help: .init(abstract: "Write the record of a rule codes coverage, conformances or unused run, from its --json lines."),
                        initial: { .init() },
                        map: Self.report
                    )
                    Command::Command.Subcommand.Case(
                        "tally",
                        help: .init(abstract: "Print how many rows each table holds."),
                        initial: { .init() },
                        map: Self.tally
                    )
                }
            }
        }

        public mutating func run() async throws(Command::Command.Error) {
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

            case .interface(var command):
                try await command.run()
                self = .interface(command)

            case .report(var command):
                try await command.run()
                self = .report(command)

            case .roles(var command):
                try await command.run()
                self = .roles(command)

            case .shapes(var command):
                try await command.run()
                self = .shapes(command)

            case .namesakes(var command):
                try await command.run()
                self = .namesakes(command)

            case .worklist(var command):
                try await command.run()
                self = .worklist(command)

            case .kinds(var command):
                try await command.run()
                self = .kinds(command)

            case .burden(var command):
                try await command.run()
                self = .burden(command)

            case .runs(var command):
                try await command.run()
                self = .runs(command)

            case .tally(var command):
                try await command.run()
                self = .tally(command)

            case .record(var command):
                try await command.run()
                self = .record(command)

            case .post(var command):
                try await command.run()
                self = .post(command)

            case .place(var command):
                try await command.run()
                self = .place(command)

            case .latest(var command):
                try await command.run()
                self = .latest(command)

            case .fork(var command):
                try await command.run()
                self = .fork(command)

            case .settings(var command):
                try await command.run()
                self = .settings(command)
            }
        }
    }
}
