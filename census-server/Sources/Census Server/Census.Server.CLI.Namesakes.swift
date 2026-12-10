public import Census
import Census_Inventory
public import Command
import JSON
import Tagged

extension Census.Server.CLI {
    public struct Namesakes: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var run: Swift.Int

        public init(database: Swift.String = "", run: Swift.Int = 0) {
            self.database = database
            self.run = run
        }
    }
}

extension Census.Server.CLI.Namesakes {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "namesakes",
            abstract: "Print each type named for an atom that its package does not take.",
            discussion: """
                One line per type goes to standard output: atom, repository, path, and kind. A type is listed when it \
                is a public nested struct, class, actor or enum with cases, in a regular target of an atom, a \
                composition or a downstream repository, and its last name has the concept of a placed atom that no \
                regular target of its repository takes. The names \(Census.Namesake.support.joined(separator: ", ")) \
                are left out. One line goes to standard error: how many types, in how many repositories, for how many \
                atoms. A listed type is a question, not a finding: X.Y may stand beside Y where the two differ in meaning.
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
        guard !database.isEmpty else { throw .validationFailed(reason: "namesakes needs --database, or CENSUS_DATABASE") }
        guard run >= 0 else { throw .validationFailed(reason: "--run \(run) is no run") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let session = try await Census.Server.CLI.session(database)
            let namesakes: [Census.Namesake]
            do throws(Census.Server.Error) {
                namesakes = try await session.namesakes(in: run == 0 ? nil : Census.Run.ID(run))
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            for namesake in namesakes { print(JSON(namesake).serialize()) }
            Census.Server.CLI.say(Self.summary(of: namesakes))
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }

    public static func summary(of namesakes: [Census.Namesake]) -> Swift.String {
        let repositories = Swift.Set(namesakes.map(\.repository)).count
        let atoms = Swift.Set(namesakes.map(\.atom)).count
        let same = namesakes.count(where: \.sharesShape)
        return "\(namesakes.count) types in \(repositories) repositories for \(atoms) atoms; \(same) with the atom's shape"
    }
}
