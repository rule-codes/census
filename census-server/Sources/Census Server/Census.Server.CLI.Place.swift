public import Census
import Census_Inventory
public import Command
import GitHub
import HTTP
import HTTP_Client
import HTTP_Client_Network
import JSON
import Tagged

extension Census.Server.CLI {
    /// `census place`: list where every repository of the owners census's inventory holds is held, and store the
    /// listing in a database or write it to a file for `census post --kind placement`.
    public struct Place: Swift.Sendable, Command::Command.`Protocol` {
        public var database: Swift.String
        public var owners: Swift.String
        public var inventory: Swift.String
        public var `public`: Swift.Bool
        public var out: Swift.String

        public init(
            database: Swift.String = "",
            owners: Swift.String = "",
            inventory: Swift.String = "",
            public: Swift.Bool = false,
            out: Swift.String = ""
        ) {
            self.database = database
            self.owners = owners
            self.inventory = inventory
            self.public = `public`
            self.out = out
        }
    }
}

extension Census.Server.CLI.Place {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "place",
            abstract: "List where every repository of the owners census's inventory holds is held.",
            discussion: """
                The owners are those --owners names, else those census's inventory holds, as --inventory serves them. \
                Each repository is listed with its visibility and whether it is archived, over GitHub's GraphQL API \
                with GH_TOKEN or what `gh auth token` prints; no repository is cloned or read, and the listing states \
                nothing of any: what the inventory states stays. An account's private repositories are listed only for \
                the account signed in; with --public only public repositories are listed, and none is removed. With \
                --out the listing is written to that file, for `census post --kind placement`; else it is stored in the \
                database. A line per owner goes to standard error, then one line to standard output: \
                {"owners":…,"placed":…}.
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
            Command::Command.Option(\.owners, name: .long(.literal("owners")), placeholder: "login,…", help: .init(abstract: "The owners to list, by login, joined by commas."))
            Command::Command.Option(\.inventory, name: .long(.literal("inventory")), placeholder: "url", help: .init(abstract: "Where census's inventory names its owners, when --owners names none; <CENSUS_SITE>/repositories/placement.json when not given."))
            Command::Command.Flag(\.public, name: .long(.literal("public")), help: .init(abstract: "List the public repositories alone, and remove none."))
            Command::Command.Option(\.out, name: .long(.literal("out")), placeholder: "file", help: .init(abstract: "Write the listing to this file instead of storing it."))
        }
    }

    public mutating func validate() throws(Command::Command.Error) {
        if inventory.isEmpty { inventory = Census.Server.CLI.site("repositories/placement.json") }
        guard !out.isEmpty || !database.isEmpty else { throw .validationFailed(reason: "place needs --out, or --database or CENSUS_DATABASE") }
        guard !owners.isEmpty || !inventory.isEmpty else { throw .validationFailed(reason: "place needs --owners, --inventory or CENSUS_SITE") }
    }

    public mutating func run() async throws(Command::Command.Error) {
        do throws(Census.Server.Error) {
            let http = HTTP.Client.network(limit: 33_554_432, timeout: .seconds(120))
            let named = owners.split(separator: ",").map { GitHub.Owner.Login(Swift.String($0)) }
            let listing = try await Census.Server.Placement.listing(
                owners: named.isEmpty ? try await Census.Server.Placement.owners(from: inventory, http: http) : named,
                public: `public`,
                at: Census.Server.Clock.now(),
                http: http,
                token: try Census.Server.Token.read(),
                progress: { Census.Server.CLI.say($0) }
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
