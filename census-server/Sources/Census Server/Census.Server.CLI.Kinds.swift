public import Census
import Census_Inventory
public import Command
public import Command_Schema
import JSON
import Tagged

extension Census.Server.CLI {
    /// `census kinds`: the kind packages of one run, and where each stands.
    public struct Kinds: Swift.Sendable, Command_Schema::Command.`Protocol` {
        public var database: Swift.String
        /// The run asked; 0 asks the latest.
        public var run: Swift.Int

        public init(database: Swift.String = "", run: Swift.Int = 0) {
            self.database = database
            self.run = run
        }
    }
}

extension Census.Server.CLI.Kinds {
    public static var configuration: Command_Schema::Command.Configuration {
        .init(
            name: "kinds",
            abstract: "Print the kind packages of a run and where each stands.",
            discussion: """
                A kind package is a package swift-x-y that declares X.Y and takes swift-x. One line per kind goes to \
                standard output: package, parent, standing, and round. The kinds fold in rounds: a kind folds when \
                none of its other dependencies reaches its parent and none is in a layer above its parent's, once the \
                kinds of earlier rounds are part of their parents; round is the round it folds in. A kind that cannot \
                fold stands on cycle or on layer, and has no round. The rule `kind package` finds those that fold.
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
        }
    }

    public mutating func validate() throws(Command_Schema::Command.Error) {
        guard !database.isEmpty else { throw .validationFailed(reason: "kinds needs --database, or CENSUS_DATABASE") }
        guard run >= 0 else { throw .validationFailed(reason: "--run \(run) is no run") }
    }

    public mutating func run() async throws(Command_Schema::Command.Error) {
        do throws(Census.Server.Error) {
            let session = try await Census.Server.CLI.session(database)
            let kinds: [Census.Kind]
            do throws(Census.Server.Error) {
                kinds = try await session.kinds(in: run == 0 ? nil : Census.Run.ID(run))
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            for kind in kinds { print(JSON(kind).serialize()) }
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
