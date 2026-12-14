public import Census
import Census_Inventory
public import Command
import JSON
import Tagged

extension Census.Server.CLI {
    public struct Burden: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var run: Swift.Int

        public init(database: Swift.String = "", run: Swift.Int = 0) {
            self.database = database
            self.run = run
        }
    }
}

extension Census.Server.CLI.Burden {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "burden",
            abstract: "Print what each library of a run makes its users resolve and not build.",
            discussion: """
                One line per library some package of the run takes goes to standard output, as the tool census_burden \
                answers it: each dependency with the targets, products and traits that take it, and each user with the \
                products it takes, the traits it has on, the dependencies it builds, those it resolves and does not build, \
                every package it resolves only because of those, and those a trait keeps away.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.database,
                name: .long(.literal("database")),
                placeholder: "url-or-file",
                help: .init(
                    abstract: "postgres://user@host:port/database, with the password in POSTGRES_PASSWORD, or the path of a SQLite file."
                ),
                environment: "CENSUS_DATABASE"
            )
            Command::Command.Option(
                \.run,
                name: .long(.literal("run")),
                placeholder: "number",
                help: .init(abstract: "The run asked; the latest unless given.")
            )
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        guard !database.isEmpty else { throw .validationFailed(reason: "burden needs --database, or CENSUS_DATABASE") }
        guard run >= 0 else { throw .validationFailed(reason: "--run \(run) is no run") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let session = try await Census.Server.CLI.session(database)
            let burdens: [Census.Burden]
            do throws(Census.Server.Error) {
                burdens = try await session.burdens(in: run == 0 ? nil : Census.Run.ID(run))
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            for burden in burdens { print(JSON(burdens: [burden]).serialize()) }
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
