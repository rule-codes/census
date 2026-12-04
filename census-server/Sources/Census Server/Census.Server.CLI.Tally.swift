public import Census
import Census_Inventory
public import Command
import JSON

extension Census.Server.CLI {
    /// `census tally`: print how many rows each table holds.
    public struct Tally: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String

        public init(database: Swift.String = "") {
            self.database = database
        }
    }
}

extension Census.Server.CLI.Tally {
    public static var configuration: Command::Command.Configuration {
        .init(name: "tally", abstract: "Print how many rows each table holds.", discussion: "One line goes to standard output: each table's name with the rows it holds, over every revision stored.")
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
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        guard !database.isEmpty else { throw .validationFailed(reason: "tally needs --database, or CENSUS_DATABASE") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let session = try await Census.Server.CLI.session(database)
            let tally: Census.Tally
            do throws(Census.Server.Error) {
                tally = try await session.tally()
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            print(JSON(tally).serialize())
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
