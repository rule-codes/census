public import Census
import Census_Inventory
public import Command
public import Command_Schema
import JSON

extension Census.Server.CLI {
    /// `census runs`: print the runs stored, oldest first.
    public struct Runs: Swift.Sendable, Command_Schema::Command.`Protocol` {
        public var database: Swift.String

        public init(database: Swift.String = "") {
            self.database = database
        }
    }
}

extension Census.Server.CLI.Runs {
    public static var configuration: Command_Schema::Command.Configuration {
        .init(name: "runs", abstract: "Print the runs stored, oldest first.", discussion: "One line per run goes to standard output: run, name, and at, in seconds since the Unix epoch.")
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
        }
    }

    public mutating func validate() throws(Command_Schema::Command.Error) {
        guard !database.isEmpty else { throw .validationFailed(reason: "runs needs --database, or CENSUS_DATABASE") }
    }

    public mutating func run() async throws(Command_Schema::Command.Error) {
        do throws(Census.Server.Error) {
            let session = try await Census.Server.CLI.session(database)
            let runs: [Census.Run]
            do throws(Census.Server.Error) {
                runs = try await session.runs()
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            for run in runs { print(JSON(run).serialize()) }
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
