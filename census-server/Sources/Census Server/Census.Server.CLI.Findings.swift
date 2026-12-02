public import Census
import Census_Inventory
public import Command
public import Command_Schema
import JSON
import Tagged

extension Census.Server.CLI {
    /// `census findings`: what the fleet rules find in one run.
    public struct Findings: Swift.Sendable, Command_Schema::Command.`Protocol` {
        public var database: Swift.String
        /// The run asked; 0 asks the latest.
        public var run: Swift.Int
        /// The rules asked; none asks them all.
        public var rules: [Census.Rule]

        public init(database: Swift.String = "", run: Swift.Int = 0, rules: [Census.Rule] = []) {
            self.database = database
            self.run = run
            self.rules = rules
        }
    }
}

extension Census.Server.CLI.Findings {
    public static var configuration: Command_Schema::Command.Configuration {
        .init(
            name: "findings",
            abstract: "Print what the fleet rules find in a run.",
            discussion: """
                One line per finding goes to standard output, rule by rule: rule, package, and detail, which is the \
                dependency, the type path, the target or the concept that breaks the rule. One line per rule goes to \
                standard error: how many findings, in how many packages, naming how many details. The rules are: \
                \(Census.Rule.allCases.map(\.rawValue).joined(separator: ", ")). Nothing is stored: a finding is \
                an answer to a rule's query over the run. A run with no finding prints nothing and exits 0.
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
                \.run,
                name: .long(.literal("run")),
                placeholder: "number",
                help: .init(abstract: "The run asked; the latest unless given.")
            )
            Command_Schema::Command.Option.Many(
                \.rules,
                name: .long(.literal("rule")),
                placeholder: "rule",
                help: .init(abstract: "A rule to ask, by its name, such as \"duplicate path\"; repeatable; every rule unless given."),
                transform: { text throws(Command_Schema::Command.Error) in
                    guard let rule = Census.Rule(rawValue: text) else {
                        throw .validationFailed(reason: "\(text) is no rule")
                    }
                    return rule
                }
            )
        }
    }

    public mutating func validate() throws(Command_Schema::Command.Error) {
        guard !database.isEmpty else { throw .validationFailed(reason: "findings needs --database, or CENSUS_DATABASE") }
        guard run >= 0 else { throw .validationFailed(reason: "--run \(run) is no run") }
    }

    public mutating func run() async throws(Command_Schema::Command.Error) {
        do throws(Census.Server.Error) {
            let asked = rules.isEmpty ? Census.Rule.allCases : rules
            let session = try await Census.Server.CLI.session(database)
            let findings: [Census.Finding]
            do throws(Census.Server.Error) {
                findings = try await session.findings(of: asked, in: run == 0 ? nil : Census.Run.ID(run))
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            for finding in findings { print(JSON(finding).serialize()) }
            for rule in asked { Census.Server.CLI.say("\(Census.Finding.Count(of: rule, in: findings))") }
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
