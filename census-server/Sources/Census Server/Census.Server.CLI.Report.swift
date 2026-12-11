public import Census
import Census_Inventory
public import Command
import Git
public import JSON
import Tagged
import Time

extension Census.Server.CLI {
    public struct Report: Swift.Sendable, Command::Command.`Protocol` {
        public var kind: Swift.String
        public var repository: Swift.String
        public var run: Swift.String
        public var platform: Swift.String
        public var out: Swift.String
        public var checkout: Swift.String
        public var lines: Swift.String

        public init(
            kind: Swift.String = "",
            repository: Swift.String = "",
            run: Swift.String = "",
            platform: Swift.String = "",
            out: Swift.String = "",
            checkout: Swift.String = "",
            lines: Swift.String = ""
        ) {
            self.kind = kind
            self.repository = repository
            self.run = run
            self.platform = platform
            self.out = out
            self.checkout = checkout
            self.lines = lines
        }
    }
}

extension Census.Server.CLI.Report {
    public static let kinds = ["coverage", "conformances", "unused"]

    public static var configuration: Command::Command.Configuration {
        .init(
            name: "report",
            abstract: "Write the record of a rule codes coverage, conformances or unused run, from its --json lines.",
            discussion: """
                Reads the lines that rule codes coverage, rule codes conformances or rule codes unused printed with \
                --json in the checkout, one JSON object each and the package's line last, and writes one record for \
                census post --kind of the same name: the repository, the head of the checkout, the platform, the run, \
                the time it started, and the lines as they were printed. A line that is no JSON object is left out. \
                The record goes to --out, else to standard output; one line goes to standard error: how many lines it \
                holds.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.kind, name: .long(.literal("kind")), placeholder: "coverage|conformances|unused", help: .init(abstract: "The command that printed the lines."))
            Command::Command.Option(\.repository, name: .long(.literal("repository")), placeholder: "owner/name", help: .init(abstract: "The repository the checkout is of."))
            Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the run that read it."))
            Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "name", help: .init(abstract: "The platform it ran on, such as linux."))
            Command::Command.Option(\.out, name: .long(.literal("out")), placeholder: "file", help: .init(abstract: "Where the record goes; standard output when not given."))
            Command::Command.Positional(\.checkout, name: "checkout", placeholder: "directory", help: .init(abstract: "The checkout the command ran in, at the head it states."))
            Command::Command.Positional(\.lines, name: "lines", placeholder: "file", help: .init(abstract: "The --json lines the command printed."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        guard Self.kinds.contains(kind) else { throw .validationFailed(reason: "--kind is coverage, conformances or unused") }
        guard repository.split(separator: "/").count == 2 else { throw .validationFailed(reason: "--repository is owner/name") }
        guard !run.isEmpty else { throw .validationFailed(reason: "report needs --run") }
        guard !checkout.isEmpty, !lines.isEmpty else { throw .validationFailed(reason: "report needs a checkout and the file of lines") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let started = Census.Server.Clock.now()
            let head = try Census.Server.CLI.Interface.head(of: checkout)
            let bytes = try await Census.Server.CLI.Read.bytes(of: lines, option: "the lines")
            let record = Self.record(
                Swift.String(decoding: bytes, as: Swift.UTF8.self),
                repository: repository,
                head: head,
                platform: platform,
                run: run,
                started: Census.Server.CLI.Record.text(started)
            )
            let held = record["lines"].array?.count ?? 0
            guard held > 0 else { throw .configuration("\(lines) holds no JSON line") }
            let text = record.serialize()
            if out.isEmpty {
                print(text)
            } else {
                try await Census.Server.CLI.Read.write(Swift.Array(text.utf8), to: out)
            }
            Census.Server.CLI.say("\(repository) at \(head): \(kind), \(held) lines")
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}

extension Census.Server.CLI.Report {
    public static func record(
        _ text: Swift.String,
        repository: Swift.String,
        head: Swift.String,
        platform: Swift.String,
        run: Swift.String,
        started: Swift.String
    ) -> JSON {
        let lines = text.split(whereSeparator: \.isNewline).compactMap { line -> JSON? in
            do throws(JSON.Error) {
                let json = try JSON.parse(Swift.String(line))
                return json.isObject ? json : nil
            } catch {
                return nil
            }
        }
        return .object([
            ("repository", .string(repository)),
            ("sha", .string(head)),
            ("platform", .string(platform)),
            ("run", .string(run)),
            ("started", .string(started)),
            ("lines", .array(lines)),
        ])
    }
}
