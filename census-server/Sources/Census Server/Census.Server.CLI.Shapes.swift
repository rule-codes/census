public import Census
import Census_Inventory
public import Command
import JSON
import Tagged

extension Census.Server.CLI {
    public struct Shapes: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var run: Swift.Int

        public init(database: Swift.String = "", run: Swift.Int = 0) {
            self.database = database
            self.run = run
        }
    }
}

extension Census.Server.CLI.Shapes {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "shapes",
            abstract: "Print the shapes that types of different repositories share under different names.",
            discussion: """
                One line per shape goes to standard output, largest group first: kind, shape, and the types that have \
                it, each with its repository and path. A struct's shape is the types of its stored properties in \
                order, two or more, with its own generic parameters by position; an enum's is its case names. One \
                line goes to standard error: how many shapes, and how many repositories are not read for their \
                shapes yet. A shape is a question, not a finding.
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
        guard !database.isEmpty else { throw .validationFailed(reason: "shapes needs --database, or CENSUS_DATABASE") }
        guard run >= 0 else { throw .validationFailed(reason: "--run \(run) is no run") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let session = try await Census.Server.CLI.session(database)
            let rows: Census.Shape.Rows
            do throws(Census.Server.Error) {
                rows = try await session.shapes(in: run == 0 ? nil : Census.Run.ID(run))
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            let report = rows.report(hiding: { _ in false })
            for shape in report.shapes { print(JSON(shape).serialize()) }
            Census.Server.CLI.say("\(report.shapes.count) shapes; \(report.unread.count) repositories not read for their shapes")
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
