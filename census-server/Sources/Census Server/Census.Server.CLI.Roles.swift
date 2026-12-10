public import Census
import Census_Inventory
public import Command
import JSON
import Tagged

extension Census.Server.CLI {
    public struct Roles: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var run: Swift.Int

        public init(database: Swift.String = "", run: Swift.Int = 0) {
            self.database = database
            self.run = run
        }
    }
}

extension Census.Server.CLI.Roles {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "roles",
            abstract: "Print which library plays each role, and who else declares its name.",
            discussion: """
                One line per library goes to standard output: role, holder, class, description and others. A role is \
                a placed library, by name. Its others are the public top-level types of its concept that another \
                library or a downstream repository declares in a regular target. One line goes to standard error: \
                how many roles, and how many of them another repository declares too. An other is a question, not a \
                finding.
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
        guard !database.isEmpty else { throw .validationFailed(reason: "roles needs --database, or CENSUS_DATABASE") }
        guard run >= 0 else { throw .validationFailed(reason: "--run \(run) is no run") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let session = try await Census.Server.CLI.session(database)
            let roles: [Census.Role]
            do throws(Census.Server.Error) {
                roles = try await session.roles(in: run == 0 ? nil : Census.Run.ID(run))
            } catch {
                await session.close()
                throw error
            }
            await session.close()
            for role in roles { print(JSON(role).serialize()) }
            Census.Server.CLI.say(Self.summary(of: roles))
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }

    public static func summary(of roles: [Census.Role]) -> Swift.String {
        "\(roles.count) roles; \(roles.count { !$0.others.isEmpty }) with a name another repository declares"
    }
}
