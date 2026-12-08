public import Census
import Census_Inventory
public import Command
import GitHub
import HTTP_Client
import HTTP_Client_Network
import JSON
import Tagged

extension Census.Server.CLI {
    /// `census place`: list where every repository of the owners the control organization names is held, and store
    /// the listing in a database or write it to a file for `census post --kind placement`.
    public struct Place: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var control: Swift.String
        public var out: Swift.String

        public init(database: Swift.String = "", control: Swift.String = "rule-codes", out: Swift.String = "") {
            self.database = database
            self.control = control
            self.out = out
        }
    }
}

extension Census.Server.CLI.Place {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "place",
            abstract: "List where every repository of the owners a control organization names is held.",
            discussion: """
                The owners are the organizations and accounts that <control>/.github's .github/metadata.yaml states under \
                places:. Each repository is listed with its visibility, whether it is archived and the class its own \
                metadata states, over GitHub's GraphQL API with GH_TOKEN or what `gh auth token` prints; no repository \
                is cloned or read. An account's private repositories are listed only for the account signed in. With \
                --out the listing is written to that file, for `census post --kind placement`; else it is stored in the \
                database, in the place of what was held of those owners. A line per owner goes to standard error, then \
                one line to standard output: {"owners":…,"placed":…}.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.database,
                name: .long(.literal("database")),
                placeholder: "url-or-file",
                help: .init(abstract: "postgres://user@host:port/database, with the password in POSTGRES_PASSWORD, or the path of a SQLite file."),
                environment: "CENSUS_DATABASE"
            )
            Command::Command.Option(\.control, name: .long(.literal("control")), placeholder: "organization", help: .init(abstract: "The organization whose .github repository names the owners."))
            Command::Command.Option(\.out, name: .long(.literal("out")), placeholder: "file", help: .init(abstract: "Write the listing to this file instead of storing it."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        guard !out.isEmpty || !database.isEmpty else { throw .validationFailed(reason: "place needs --out, or --database or CENSUS_DATABASE") }
        guard !control.isEmpty else { throw .validationFailed(reason: "--control names no organization") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let listing = try await Census.Server.Placement.listing(
                control: .init(control),
                at: Census.Server.Clock.now(),
                http: .network(limit: 33_554_432, timeout: .seconds(120)),
                token: try Census.Server.Token.read(),
                progress: { Census.Server.CLI.say("census: \($0)") }
            )
            let placed: Swift.Int
            if out.isEmpty {
                let session = try await Census.Server.CLI.session(database)
                do throws(Census.Server.Error) {
                    placed = Swift.Int(clamping: try await session.place(listing))
                } catch {
                    await session.close()
                    throw error
                }
                await session.close()
            } else {
                try await Census.Server.CLI.Read.write(Swift.Array(JSON(listing).serialize().utf8), to: out)
                placed = listing.placements.count
            }
            print(JSON.object([("owners", .number(listing.owners.count)), ("placed", .number(placed))]).serialize())
        } catch {
            throw Census.Server.CLI.failure(error)
        }
    }
}
