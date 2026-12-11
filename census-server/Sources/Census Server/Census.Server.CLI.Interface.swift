public import Census
import Census_Inventory
public import Command
public import Compiler
public import Compiler_Symbol_Graph
import Git
public import JSON
import Path
import Process
import Tagged
import Time

extension Census.Server.CLI {
    public struct Interface: Swift.Sendable, Command::Command.`Protocol` {
        public var repository: Swift.String
        public var run: Swift.String
        public var platform: Swift.String
        public var out: Swift.String
        public var checkout: Swift.String

        public init(repository: Swift.String = "", run: Swift.String = "", platform: Swift.String = "", out: Swift.String = "", checkout: Swift.String = "") {
            self.repository = repository
            self.run = run
            self.platform = platform
            self.out = out
            self.checkout = checkout
        }
    }
}

extension Census.Server.CLI.Interface {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "interface",
            abstract: "Write the public interface of a checkout, read from the symbol graph the compiler writes.",
            discussion: """
                Runs swift package dump-symbol-graph in the checkout, with every trait and else with none, and writes \
                one record for census post --kind interface: the repository, the head of the checkout, the platform, \
                the run, the time it started, and per module of the package every public symbol the files of its own target declare, \
                with its kind, its name, its declaration and its conformances. Copyable, Escapable and \
                SendableMetatype are left out: a type has them by default, or by another conformance it states. The record goes to --out, else to standard output; one \
                line goes to standard error: how many symbols in how many modules.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.repository, name: .long(.literal("repository")), placeholder: "owner/name", help: .init(abstract: "The repository the checkout is of."))
            Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the run that reads it."))
            Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "name", help: .init(abstract: "The platform it is read on, such as linux."))
            Command::Command.Option(\.out, name: .long(.literal("out")), placeholder: "file", help: .init(abstract: "Where the record goes; standard output when not given."))
            Command::Command.Positional(\.checkout, name: "checkout", placeholder: "directory", help: .init(abstract: "The checkout, at the head it states."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        guard repository.split(separator: "/").count == 2 else { throw .validationFailed(reason: "--repository is owner/name") }
        guard !run.isEmpty else { throw .validationFailed(reason: "interface needs --run") }
        guard !checkout.isEmpty else { throw .validationFailed(reason: "interface needs a checkout") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let started = Census.Server.Clock.now()
            let head = try Self.head(of: checkout)
            let directory = try Self.graphs(of: checkout)
            let directories = try Self.directories(of: checkout)
            var graphs: [Compiler.Symbol.Graph] = []
            for name in Census.Server.CLI.Record.names(in: directory) where name.hasSuffix(".symbols.json") {
                let bytes = try await Census.Server.CLI.Read.bytes(of: directory + "/" + name, option: "the symbol graph")
                do throws(Compiler.Symbol.Graph.Error) {
                    graphs.append(try Compiler.Symbol.Graph(parsing: bytes))
                } catch {
                    throw .configuration("\(name) is no symbol graph: \(error)")
                }
            }
            let record = Self.record(
                graphs,
                repository: repository,
                head: head,
                platform: platform,
                run: run,
                started: Census.Server.CLI.Record.text(started),
                directories: directories
            )
            let modules = record["modules"].array ?? []
            let symbols = modules.reduce(0) { $0 + ($1["symbols"].array?.count ?? 0) }
            let text = record.serialize()
            if out.isEmpty {
                print(text)
            } else {
                try await Census.Server.CLI.Read.write(Swift.Array(text.utf8), to: out)
            }
            Census.Server.CLI.say("\(repository) at \(head): \(symbols) public symbols in \(modules.count) modules")
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}

extension Census.Server.CLI.Interface {
    public static func record(
        _ graphs: [Compiler.Symbol.Graph],
        repository: Swift.String,
        head: Swift.String,
        platform: Swift.String,
        run: Swift.String,
        started: Swift.String,
        directories: [Swift.String: Swift.String] = [:]
    ) -> JSON {
        var modules: [Swift.String] = []
        var symbols: [Swift.String: [(name: Swift.String, json: JSON)]] = [:]
        for graph in graphs {
            if symbols[graph.module] == nil {
                modules.append(graph.module)
                symbols[graph.module] = []
            }
            for symbol in directories[graph.module].map(graph.declared(in:)) ?? graph.declared {
                let conformances = graph.conformances(of: symbol).filter { conformance in
                    !["Swift.Copyable", "Swift.Escapable", "Swift.SendableMetatype"].contains(conformance.protocol)
                }
                if symbol.kind == "extension", conformances.isEmpty { continue }
                let declaration = symbol.requirements.isEmpty ? symbol.declaration : symbol.declaration + " where " + symbol.requirements.joined(separator: ", ")
                symbols[graph.module, default: []].append(
                    (
                        symbol.name,
                        JSON.object([
                            ("kind", .string(symbol.kind)),
                            ("name", .string(symbol.name)),
                            ("declaration", .string(declaration)),
                            ("conformances", .array(conformances.map { JSON.string($0.description) })),
                        ])
                    )
                )
            }
        }
        return .object([
            ("repository", .string(repository)),
            ("sha", .string(head)),
            ("platform", .string(platform)),
            ("run", .string(run)),
            ("started", .string(started)),
            (
                "modules",
                .array(
                    modules.sorted().map { module in
                        JSON.object([
                            ("module", .string(module)),
                            (
                                "symbols",
                                .array(
                                    (symbols[module] ?? []).enumerated()
                                        .sorted { $0.element.name == $1.element.name ? $0.offset < $1.offset : $0.element.name < $1.element.name }
                                        .map(\.element.json)
                                )
                            ),
                        ])
                    }
                )
            ),
        ])
    }

    static func head(of checkout: Swift.String) throws(Census.Server.Error) -> Swift.String {
        let output = try Self.spawn("git", ["-C", checkout, "rev-parse", "HEAD"], in: nil, seconds: 60)
        let head = Swift.String(decoding: output, as: Swift.UTF8.self).filter { !$0.isWhitespace }
        guard Git.Object.ID(rawValue: head) != nil else { throw .configuration("\(checkout) has no head") }
        return head
    }

    static func directories(of checkout: Swift.String) throws(Census.Server.Error) -> [Swift.String: Swift.String] {
        let output = try Self.spawn("swift", ["package", "describe", "--type", "json"], in: checkout, seconds: 600)
        let text = Swift.String(decoding: output, as: Swift.UTF8.self)
        let description: JSON
        do throws(JSON.Error) {
            description = try JSON.parse(Swift.String(text[(text.firstIndex(of: "{") ?? text.startIndex)...]))
        } catch {
            throw .configuration("swift package describe in \(checkout) wrote no JSON: \(error)")
        }
        let root = Swift.String(description["path"])
        var directories: [Swift.String: Swift.String] = [:]
        for target in description["targets"].array ?? [] {
            let module = Swift.String(target["c99name"])
            let path = Swift.String(target["path"])
            guard !module.isEmpty, !path.isEmpty else { continue }
            directories[module] = path.hasPrefix("/") ? path : root + "/" + path
        }
        return directories
    }

    static func graphs(of checkout: Swift.String) throws(Census.Server.Error) -> Swift.String {
        let dump = ["dump-symbol-graph", "--skip-synthesized-members", "--minimum-access-level", "public"]
        let output: [Swift.UInt8]
        do throws(Census.Server.Error) {
            output = try Self.spawn("swift", ["package", "--enable-all-traits"] + dump, in: checkout, seconds: 3600)
        } catch {
            Census.Server.CLI.say("\(checkout): with every trait it did not build (\(error)); read again with its default traits")
            output = try Self.spawn("swift", ["package"] + dump, in: checkout, seconds: 3600)
        }
        let marker = "Files written to "
        for line in Swift.String(decoding: output, as: Swift.UTF8.self).split(separator: "\n") where line.hasPrefix(marker) {
            return Swift.String(line.dropFirst(marker.count)).filter { $0 != "\r" }
        }
        throw .configuration("dump-symbol-graph in \(checkout) named no directory")
    }

    static func spawn(_ executable: Swift.String, _ arguments: [Swift.String], in directory: Swift.String?, seconds: Swift.Int64) throws(Census.Server.Error) -> [Swift.UInt8] {
        var place: Path::Path?
        if let directory {
            do throws(Path::Path.Error) {
                place = try Path::Path(validating: directory)
            } catch {
                throw .configuration("\(directory) is not a path: \(error)")
            }
        }
        let result: Process.Output
        do throws(Process.Error) {
            result = try Process.Spawn.run(
                .init(
                    executable: "/usr/bin/env",
                    arguments: [executable] + arguments,
                    stdout: .pipe,
                    stderr: .pipe,
                    directory: place,
                    timeout: .seconds(seconds)
                )
            )
        } catch {
            throw .configuration("\(executable) did not run: \(error)")
        }
        guard result.status == .exited(code: 0) else {
            let said = Swift.String(decoding: (result.stderr ?? []).suffix(2000), as: Swift.UTF8.self)
            throw .configuration("\(executable) \(arguments.joined(separator: " ")) failed (\(result.status)): \(said)")
        }
        return result.stdout ?? []
    }
}
