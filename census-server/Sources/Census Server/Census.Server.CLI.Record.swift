import Byte
import Calendar_Gregorian
public import Census
import Census_Inventory
public import Command
import Environment
import File_System
import GitHub
import HTTP_Client
import HTTP_Client_Network
import IETF_RFC_3339
import JSON
import Kernel
import Operation
import Operation_Walk
import Path
import Tagged
import Thread
import Time

extension Census.Server.CLI {
    public struct Record: Swift.Sendable, Command::Command.`Protocol` {
        public var platform: Swift.String
        public var work: Swift.String
        public var sweeps: Swift.String
        public var run: Swift.String
        public var started: Swift.String
        public var rule: Swift.String
        public var probe: Swift.Bool
        public var narrow: Swift.Bool
        public var partial: Swift.Bool

        public init(
            platform: Swift.String = "",
            work: Swift.String = "",
            sweeps: Swift.String = "",
            run: Swift.String = "",
            started: Swift.String = "",
            rule: Swift.String = "",
            probe: Swift.Bool = false,
            narrow: Swift.Bool = false,
            partial: Swift.Bool = false
        ) {
            self.platform = platform
            self.work = work
            self.sweeps = sweeps
            self.run = run
            self.started = started
            self.rule = rule
            self.probe = probe
            self.narrow = narrow
            self.partial = partial
        }
    }
}

extension Census.Server.CLI.Record {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "record",
            abstract: "Write the record of a sweep and its platform's state from what the sweep's jobs left behind.",
            discussion: """
                --work holds plan.json and heads.json, and what each part wrote: results-*.jsonl, timing-*.json and \
                toolchain-*.json, lint-*.jsonl from the lint, and allocations-*.jsonl, validate-*.jsonl, hops-*.jsonl, \
                hidden-*.jsonl, readme-*.jsonl, interface-*.jsonl, coverage-*.jsonl, conformances-*.jsonl and settings-*.jsonl from the \
                checks, one line per repository, and expectations-*.jsonl, one line of `rule codes sweep expectations` \
                per loosened test expectation, with the repository as name. --sweeps is a checkout of the branch sweeps. The \
                record is written to records/<platform>/<time>-<run>.json there, under <platform>-probe for --probe, and \
                state/<platform>.json takes the sweep's heads, its green repositories and what it linted; a probe changes \
                no state, and a --partial sweep keeps the heads of the last whole one. --run is the address of the \
                workflow run, whose jobs and their times are read from GitHub with GH_TOKEN; without a token the record \
                holds no jobs. The record says its scope (probe; narrow for --narrow, a sweep after a push of the \
                moved repositories and their dependents; or whole) and the repositories it tested. One line goes to \
                standard output: the record's path and its counts by state. When \
                GITHUB_STEP_SUMMARY names a file, a table of the counts and the red repositories is added to it.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "name", help: .init(abstract: "The record's platform, such as linux or windows."))
            Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "What the sweep's jobs left behind."))
            Command::Command.Option(\.sweeps, name: .long(.literal("sweeps")), placeholder: "directory", help: .init(abstract: "A checkout of the branch sweeps."))
            Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the workflow run."))
            Command::Command.Option(\.started, name: .long(.literal("started")), placeholder: "time", help: .init(abstract: "When the sweep started, in RFC 3339."))
            Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "commit", help: .init(abstract: "The commit of rule the sweep ran."))
            Command::Command.Flag(\.probe, name: .long(.literal("probe")), help: .init(abstract: "The sweep tested some repositories only."))
            Command::Command.Flag(\.narrow, name: .long(.literal("narrow")), help: .init(abstract: "The sweep tested the moved repositories and their dependents only."))
            Command::Command.Flag(\.partial, name: .long(.literal("partial")), help: .init(abstract: "A part was cancelled or got no runner."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        guard !platform.isEmpty, !work.isEmpty, !sweeps.isEmpty, !run.isEmpty, !started.isEmpty else {
            throw .validationFailed(reason: "record needs --platform, --work, --sweeps, --run and --started")
        }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let now = Census.Server.Clock.now()
            let directory = try Census.Server.CLI.directory(work, option: "--work")
            let branch = try Census.Server.CLI.directory(sweeps, option: "--sweeps")
            let names = Census.Server.CLI.Record.names(in: directory.string)
            func object(_ name: Swift.String) async throws(Census.Server.Error) -> JSON {
                try Self.json(try await Census.Server.CLI.Read.bytes(of: "\(directory.string)/\(name)", option: "--work"), file: name)
            }
            func each(_ prefix: Swift.String, _ suffix: Swift.String) async throws(Census.Server.Error) -> [JSON] {
                var values: [JSON] = []
                for name in names where name.hasPrefix(prefix) && name.hasSuffix(suffix) {
                    let bytes = try await Census.Server.CLI.Read.bytes(of: "\(directory.string)/\(name)", option: "--work")
                    for line in bytes.split(separator: 0x0A) where !line.allSatisfy({ $0 == 0x20 || $0 == 0x09 || $0 == 0x0D }) {
                        values.append(try Self.json(Swift.Array(line), file: name))
                    }
                }
                return values
            }
            let finished = Self.text(now)
            let sweep = Census.Sweep.Work(
                platform: platform,
                probe: probe,
                narrow: narrow,
                partial: partial,
                run: run,
                started: started,
                finished: finished,
                rule: rule,
                plan: try await object("plan.json"),
                heads: try await object("heads.json").array ?? [],
                results: try await each("results-", ".jsonl"),
                timings: try await each("timing-", ".json"),
                toolchains: try await each("toolchain-", ".json"),
                jobs: await Self.jobs(of: run),
                lint: try await each("lint-", ".jsonl"),
                allocations: try await each("allocations-", ".jsonl"),
                validate: try await each("validate-", ".jsonl"),
                hops: try await each("hops-", ".jsonl"),
                hidden: try await each("hidden-", ".jsonl"),
                readme: try await each("readme-", ".jsonl"),
                interface: try await each("interface-", ".jsonl"),
                coverage: try await each("coverage-", ".jsonl"),
                conformances: try await each("conformances-", ".jsonl"),
                settings: try await each("settings-", ".jsonl"),
                expectations: try await each("expectations-", ".jsonl")
            )
            let lost = sweep.lost
            guard lost.isEmpty else {
                let names = lost.prefix(10).map { "\(Swift.String($0["owner"]))/\(Swift.String($0["name"]))" }.joined(separator: ", ")
                throw .configuration("\(lost.count) results match no tested repository of the plan, so the record would lose them: \(names)")
            }
            let name = "records/\(sweep.kind)/\(Self.stamp(now))-\(run.split(separator: "/").last.map(Swift.String.init) ?? "run").json"
            let file: Path
            do throws(Path.Error) {
                file = try Path(validating: name)
            } catch {
                throw .configuration("the record \(name) is no path: \(error)")
            }
            let record = JSON(record: sweep)
            let statePath = "\(branch.string)/state/\(platform).json"
            let held: JSON
            if Self.names(in: "\(branch.string)/state").contains("\(platform).json") {
                held = try Self.json(try await Census.Server.CLI.Read.bytes(of: statePath, option: "--sweeps"), file: statePath)
            } else {
                held = .object([("heads", .object([])), ("green", .object([]))])
            }
            for folder in ["records/\(sweep.kind)", "state"] {
                _ = try Census.Server.CLI.directory("\(branch.string)/\(folder)", option: "--sweeps", creating: true)
            }
            try await Census.Server.CLI.Read.write(Swift.Array(record.serialize().utf8), to: "\(branch.string)/\(file.string)")
            if !sweep.probe {
                try await Census.Server.CLI.Read.write(Swift.Array(JSON(state: held, after: sweep, record: file).serialize().utf8), to: statePath)
            }
            try await Self.summarize(record)
            print(JSON.object([("record", .string(file.string)), ("counts", record["counts"])]).serialize())
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}

extension Census.Server.CLI.Record {
    static func names(in path: Swift.String) -> [Swift.String] {
        guard let directory = try? File.Path(path) else { return [] }
        guard let entries = try? File.Directory.Contents.list(at: File.Directory(directory)) else { return [] }
        return entries.filter { $0.type == .file }.map { Swift.String(lossy: $0.name) }.sorted()
    }

    static func json(_ bytes: [Swift.UInt8], file: Swift.String) throws(Census.Server.Error) -> JSON {
        do throws(JSON.Error) {
            return try JSON.parse(bytes.map { Byte($0) })
        } catch {
            throw .configuration("\(file) is no JSON: \(error)")
        }
    }

    static func stamp(_ instant: Time.Instant) -> Swift.String {
        Self.text(instant).filter { $0 != ":" }
    }

    static func text(_ instant: Time.Instant) -> Swift.String {
        IETF.RFC.`3339`.DateTime(time: Calendar.Gregorian.Moment(instant)).description
    }

    static func jobs(of address: Swift.String) async -> [GitHub.Workflow.Run.Job] {
        let parts = address.split(separator: "/")
        guard
            parts.count >= 6, parts[parts.count - 2] == "runs",
            let id = Swift.UInt64(parts[parts.count - 1]),
            let repository = GitHub.Repository.Slug("\(parts[parts.count - 5])/\(parts[parts.count - 4])")
        else {
            Census.Server.CLI.say("::warning::\(address) is no workflow run: the record holds no jobs")
            return []
        }
        guard let token = Environment.read("GH_TOKEN"), !token.isEmpty else {
            Census.Server.CLI.say("::warning::GH_TOKEN is not set: the record holds no jobs")
            return []
        }
        guard let limit = Operation.Walk.Limit(pages: 10, items: 1_000) else { return [] }
        do {
            let github = try Census.Server.Token(token).api(over: .network(limit: 33_554_432, timeout: .seconds(60)))
            return try await GitHub.Workflows.Jobs.walk(on: github.workflows, from: .init(repository: repository, run: .init(id)), limit: limit)
        } catch {
            Census.Server.CLI.say("::warning::the run's jobs could not be read: \(error)")
            return []
        }
    }

    static func summarize(_ record: JSON) async throws(Census.Server.Error) {
        guard let path = Environment.read("GITHUB_STEP_SUMMARY"), !path.isEmpty else { return }
        var lines = ["### \(Swift.String(record["platform"])) sweep", "", "| State | Repositories |", "|---|---|"]
        for (state, count) in record["counts"].object ?? [] { lines.append("| \(state) | \(Swift.Int(count) ?? 0) |") }
        lines += ["", "Red:"]
        for result in record["results"].array ?? [] where Swift.String(result["state"]) == "red" {
            lines.append("- `\(Swift.String(result["name"]))`: \(Swift.String(Swift.String(result["detail"]).prefix(300)))")
        }
        let held = (try? await Census.Server.CLI.Read.bytes(of: path, option: "GITHUB_STEP_SUMMARY")) ?? []
        try await Census.Server.CLI.Read.write(held + Swift.Array((lines.joined(separator: "\n") + "\n").utf8), to: path)
    }
}
