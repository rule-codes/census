import Async_Fanout
import Byte
import Cardinal
import Census
import Census_Inventory
import Census_Store
@testable import Census_Server
import Census_Test_Support
import Command
import Environment
import File_System
import File_System_Test_Support
import GitHub
import HTTP
import HTTP_Router
import HTTP_Router_Interface
import IETF_RFC_9110
import ISO_9075_Call_Level_Interface
import ISO_9945_Kernel_Identity
import JSON
import Path
import PostgreSQL
import Tagged
import Testing
import Time

@Suite(.timeLimit(.minutes(1))) struct `Census.Server Tests` {
    /// What the rules find in the unsound reading when no placement is stored: all but `private dependency`, which
    /// needs a placement that says a repository is private.
    static var unplaced: [Census.Finding] { Census.Run.Reading.Unsound.findings.filter { $0.rule != .privateDependency } }

    @Test func `a PostgreSQL URL names a server, and anything else a SQLite file`() throws {
        var expected = PostgreSQL.Configuration(host: "localhost", port: 5433, user: "invented", password: "secret", database: "fleet")
        #expect(try Census.Server.Database("postgres://invented@localhost:5433/fleet", password: "secret") == .postgreSQL(expected))
        expected.password = nil
        #expect(try Census.Server.Database("postgresql://invented@localhost:5433/fleet", password: nil) == .postgreSQL(expected))
        #expect(try Census.Server.Database("/tmp/invented.sqlite", password: "secret") == .sqlite(Path::Path(validating: "/tmp/invented.sqlite")))
    }

    @Test func `a URL without a host names the socket of the server on this machine, as the user the process runs as`() throws {
        let account = try #require(try ISO.`9945`.Kernel.User.Database.find(uid: ISO.`9945`.Kernel.User.Effective.id())?.name)
        let expected = PostgreSQL.Configuration(host: PostgreSQL.Configuration.defaultSocketDirectory, user: account, database: "census")
        #expect(try Census.Server.Database("postgres:///census", password: nil) == .postgreSQL(expected))
        #expect(expected.socket == "\(PostgreSQL.Configuration.defaultSocketDirectory)/.s.PGSQL.5432")
    }

    @Test func `a password in the URL is refused: it comes from the environment`() {
        #expect(throws: Census.Server.Error.configuration("the database URL holds a password: set POSTGRES_PASSWORD instead")) {
            try Census.Server.Database("postgres://invented:secret@localhost/fleet", password: nil)
        }
    }

    @Test func `a session migrates the database it opens, ingests a reading as a run, asks the rules and leaves one file`() async throws {
        try await File.Directory.temporary { scratch in
            let file = "\(scratch.path.string)/census.sqlite"
            let session = try await Census.Server.Session(try Census.Server.Database(file, password: nil))
            #expect(try await session.runs() == [])
            #expect(try await session.ingest(.sound) == .init(run: 1, stored: 7, known: 0))
            #expect(try await session.findings() == [])
            #expect(try await session.ingest(.unsound) == .init(run: 2, stored: 7, known: 0))
            #expect(try await session.findings() == Self.unplaced)
            #expect(try await session.findings(of: [.gluePackage], in: 1) == [])
            await session.close()
            #expect(File.System.Stat.exists(at: try File.Path(file)))
            #expect(!File.System.Stat.exists(at: try File.Path(file + "-wal")))

            let again = try await Census.Server.Session(try Census.Server.Database(file, password: nil))
            #expect(try await again.runs().map(\.name) == ["sound", "unsound"])
            #expect(try await again.tally().revisions == 14)
            await again.close()
        }
    }

    static func underived<Database: ISO.`9075`.Database>(in database: Database) async throws -> Census.Run.ID? {
        try await Census.Store(database).derive()
    }

    @Test func `a placement the command writes leaves the run derived, with what the placement states`() async throws {
        try await File.Directory.temporary { scratch in
            let session = try await Census.Server.Session(try Census.Server.Database("\(scratch.path.string)/census.sqlite", password: nil))
            _ = try await session.ingest(.unsound)
            let listing = Census.Placement.Listing(
                owners: [Census.Laws.organization],
                placements: Census.Run.Reading.Unsound.placements,
                at: Census.Run.Reading.unsound.at
            )
            _ = try await session.place(listing)
            #expect(try await Self.underived(in: session.database) == nil)
            #expect(try await session.findings() == Census.Run.Reading.Unsound.findings)
            await session.close()
        }
    }

    @Test func `the work list is a run's findings, lowest package first, each with its action, and the kinds are listed where they stand`() async throws {
        try await File.Directory.temporary { scratch in
            let session = try await Census.Server.Session(try Census.Server.Database("\(scratch.path.string)/census.sqlite", password: nil))
            _ = try await session.ingest(.unsound)
            let (findings, kinds, worklist) = try await session.worklist()
            #expect(findings == (try await session.findings()))
            #expect(kinds == (try await session.kinds()))
            await session.close()

            #expect(kinds == Census.Run.Reading.Unsound.kinds)
            #expect(Set(worklist.items) == Set(findings.map(Census.Worklist.Item.init)))
            #expect(worklist.items.count == findings.count)
            #expect(
                worklist.items.prefix(5).map { JSON($0).serialize() } == [
                    #"{"rule":"package cycle","package":"stack/alpha","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"stack/alpha-beta"}"#,
                    #"{"rule":"package cycle","package":"stack/alpha-beta","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"stack/alpha"}"#,
                    #"{"rule":"package cycle","package":"stack/gamma","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"stack/alpha"}"#,
                    #"{"rule":"duplicate path","package":"stack/gamma","action":"nest the type under a path the package owns, or use the owner's","detail":"Alpha.Beta"}"#,
                    #"{"rule":"class placement","package":"stack/gamma","action":"state the class it can have: it needs nothing beyond that class","detail":"atom"}"#,
                ]
            )
            #expect(kinds.map { JSON($0).serialize() }.last == #"{"package":"stack/alpha-delta","parent":"stack/alpha","standing":"fold","round":1}"#)
            #expect(kinds.map { JSON($0).serialize() }.first == #"{"package":"stack/alpha-beta","parent":"stack/alpha","standing":"cycle"}"#)
            let summary = Census.Server.CLI.Worklist.summary(of: worklist, findings: findings, kinds: kinds)
            #expect(summary.first == "package cycle: 3 findings, 3 packages, 2 details")
            #expect(summary.suffix(2) == ["kinds: 2 packages: 1 fold, 1 cycle, 0 class", "8 items in 6 packages"])
            #expect(Census.Server.CLI.Worklist.summary(of: .init([]), findings: [], kinds: []) == ["0 items in 0 packages"])
        }
    }

    @Test func `a reading with uncommitted changes is refused whole`() async throws {
        try await File.Directory.temporary { scratch in
            let session = try await Census.Server.Session(try Census.Server.Database("\(scratch.path.string)/census.sqlite", password: nil))
            var reading = Census.Run.Reading.sound
            let first = reading.revisions[0]
            reading.revisions[0] = .init(
                revision: .init(repository: first.revision.repository, commit: first.revision.commit, dirty: true),
                packages: first.packages
            )
            await #expect(throws: Census.Server.Error.dirty(["stack/alpha"])) { try await session.ingest(reading) }
            #expect(try await session.runs() == [])
            #expect(try await session.tally() == Census.Tally())
            await session.close()
        }
    }

    @Test func `tables written earlier are read as a run, with the name and the instant the command gives`() async throws {
        try await File.Directory.temporary { scratch in
            try Census.Inventory.Tables(.unsound).write(into: scratch)
            let at = Time.Instant(secondsSinceUnixEpoch: 1_795_100_000)
            let reading = try await Census.Server.Source.tables(scratch.path)
                .reading(name: "from tables", at: at, scratch: "\(scratch.path.string)/scratch", fanout: .init(jobs: 1))
            #expect(reading.name == "from tables")
            #expect(reading.at == at)
            #expect(reading.revisions.map(\.revision) == Census.Run.Reading.unsound.revisions.map(\.revision))
        }
    }

    @Test func `the ingest command stores a run from tables into the database it names`() async throws {
        try await File.Directory.temporary { scratch in
            let tables = "\(scratch.path.string)/tables"
            try File.Directory(try File.Path(tables)).create.recursive()
            try Census.Inventory.Tables(.unsound).write(into: try File.Directory(validating: tables))
            let file = "\(scratch.path.string)/census.sqlite"
            // The tables carry no class: census's inventory states each one, and the store gives it to the run.
            let inventory = try await Census.Server.Session(try Census.Server.Database(file, password: nil))
            let placements = Census.Run.Reading.Unsound.placements.filter { $0.visibility == .public }
            _ = try await inventory.place(.init(owners: [Census.Laws.organization], placements: placements, at: .init(secondsSinceUnixEpoch: 0)))
            await inventory.close()
            var command = try Command.parse(
                Census.Server.CLI.self,
                from: ["ingest", "--database", file, "--tables", tables, "--name", "invented"],
                initial: .tally(.init())
            )
            try await command.run()
            let session = try await Census.Server.Session(try Census.Server.Database(file, password: nil))
            #expect(try await session.runs().map(\.name) == ["invented"])
            #expect(try await session.findings() == Self.unplaced)
            await session.close()
        }
    }

    static func answer(_ status: IETF.RFC.`9110`.Status, _ json: JSON, link: Swift.String? = nil) -> HTTP.Router.Response {
        Self.answer(status, bytes: json.serialize(as: [Swift.UInt8].self), link: link)
    }

    static func answer(_ status: IETF.RFC.`9110`.Status, bytes: [Swift.UInt8], link: Swift.String? = nil) -> HTTP.Router.Response {
        var response = HTTP.Router.Response(status: status)
        if let link { response.headers.append(IETF.RFC.`9110`.Field(name: .init(unchecked: "Link"), value: .init(unchecked: link))) }
        response.content = bytes.map(Byte.init(bitPattern:))
        return response
    }

    static func answer(_ status: IETF.RFC.`9110`.Status, page: GitHub.Owner.Repositories.Page) -> HTTP.Router.Response {
        var bytes: [Swift.UInt8] = []
        do throws(JSON.Error) {
            try GitHub.Owner.Repositories.Page.coder.serialize(page, into: &bytes)
        } catch {
            return Self.answer(IETF.RFC.`9110`.Status(500), .object([("message", .string("\(error)"))]))
        }
        return Self.answer(status, bytes: bytes)
    }

    static func summary(_ id: Swift.Int, _ name: Swift.String, archived: Bool = false, disabled: Bool = false, visibility: Swift.String = "public") -> JSON {
        .object([
            ("id", .number(id)), ("name", .string(name)), ("archived", .bool(archived)), ("disabled", .bool(disabled)),
            ("fork", .bool(false)), ("visibility", .string(visibility)),
        ])
    }

    @Test func `the fleet read lists each repository of the organization once, without the archived and the disabled`() async throws {
        let github = GitHub.API(sending: { request in
            switch request.target.reference {
            case "/orgs/invented/repos?type=all&per_page=100&page=1":
                return Self.answer(
                    .ok,
                    .array([Self.summary(1, "alpha"), Self.summary(2, "beta", archived: true), Self.summary(3, "gamma", visibility: "private")]),
                    link: #"<https://api.github.com/organizations/9/repos?type=all&per_page=100&page=2>; rel="next""#
                )
            case "/orgs/invented/repos?type=all&per_page=100&page=2":
                return Self.answer(.ok, .array([Self.summary(3, "gamma", visibility: "private"), Self.summary(4, "delta", disabled: true), Self.summary(5, "epsilon")]))
            default:
                return Self.answer(.notFound, .object([("message", .string("Not Found"))]))
            }
        })
        let listed = try await Census.Server.Fleet.listing("invented", github: github)
        #expect(listed.map(\.description) == ["invented/alpha", "invented/gamma", "invented/epsilon"])
    }

    static func owner(_ request: HTTP.Router.Request, pages: [Swift.String?: GitHub.Owner.Repositories.Page]) -> HTTP.Router.Response {
        guard
            let content = request.content,
            let asked = try? GitHub.Owner.Repositories.coder.parse(content.span)
        else { return Self.answer(.badRequest, .object([("message", .string("Bad"))])) }
        let none = GitHub.Owner.Repositories.Page(kind: nil, total: 0, entries: [], next: nil)
        guard asked.owner == "invented" else { return Self.answer(.ok, page: none) }
        let empty = GitHub.Owner.Repositories.Page(kind: .user, total: 3, entries: [], next: nil)
        return Self.answer(.ok, page: pages[asked.after] ?? empty)
    }

    @Test func `a repository is placed where GitHub holds it, page by page, and an owner GitHub does not know is gone`() async throws {
        let first = GitHub.Owner.Repositories.Page(
            kind: .user,
            total: 3,
            entries: [
                .init(name: "alpha", visibility: .public, archived: false, description: "An alpha library."),
                .init(name: "beta", visibility: .private, archived: true, empty: true, description: nil),
            ],
            next: "c1"
        )
        let second = GitHub.Owner.Repositories.Page(
            kind: .user,
            total: 3,
            entries: [.init(name: "gamma", visibility: .public, archived: false, description: nil)],
            next: nil
        )
        let github = GitHub.API(sending: { request in Self.owner(request, pages: [nil: first, "c1": second]) })
        let read = try await Census.Server.Placement.entries(of: "invented", public: false, github: github)
        #expect(read.kind == .user)
        #expect(read.entries.map { Census.Server.Placement.placement($0, of: "invented") } == [
            Census.Placement(repository: .init("invented/alpha")!, visibility: .public, archived: false, description: "An alpha library."),
            Census.Placement(repository: .init("invented/beta")!, visibility: .private, archived: true),
            Census.Placement(repository: .init("invented/gamma")!, visibility: .public, archived: false),
        ])
        #expect(try await Census.Server.Fleet.account("invented", github: github).map(\.description) == ["invented/alpha", "invented/gamma"])
        #expect(try await Census.Server.Placement.entries(of: "nobody", public: false, github: github).kind == nil)
        let short = GitHub.API(sending: { request in Self.owner(request, pages: [nil: first]) })
        await #expect(throws: Census.Server.Error.self) { try await Census.Server.Placement.entries(of: "invented", public: false, github: short) }
    }

    @Test func `the commands parse what the guide spells`() throws {
        let initial = Census.Server.CLI.tally(.init())
        let ingest = try Command.parse(
            Census.Server.CLI.self,
            from: ["ingest", "--database", "postgres://invented@localhost/fleet", "--cache", "/tmp/cache", "--roster", "roster.txt", "invented/alpha"],
            initial: initial
        )
        guard case .ingest(let read) = ingest else {
            Issue.record("\(ingest)")
            return
        }
        #expect(read.cache == "/tmp/cache")
        #expect(read.roster == "roster.txt")
        #expect(read.repositories == ["invented/alpha"])
        #expect(read.remote == "https://github.com/")

        let fleet = try Command.parse(
            Census.Server.CLI.self,
            from: ["fetch", "--cache", "/tmp/cache", "--control", "invented", "--account", "someone", "--account", "other"],
            initial: initial
        )
        guard case .fetch(let fetched) = fleet else {
            Issue.record("\(fleet)")
            return
        }
        #expect(fetched.control == "invented")
        #expect(fetched.accounts == ["someone", "other"])
        #expect(fetched.roster.isEmpty && fetched.repositories.isEmpty)

        let governed = try Command.parse(
            Census.Server.CLI.self,
            from: ["ingest", "--database", "census.sqlite", "--cache", "/tmp/cache", "--control", "invented"],
            initial: initial
        )
        guard case .ingest(let heads) = governed else {
            Issue.record("\(governed)")
            return
        }
        #expect(heads.control == "invented")

        let findings = try Command.parse(
            Census.Server.CLI.self,
            from: ["findings", "--database", "census.sqlite", "--rule", "duplicate path", "--rule", "glue package", "--run", "2"],
            initial: initial
        )
        guard case .findings(let asked) = findings else {
            Issue.record("\(findings)")
            return
        }
        #expect(asked.rules == [.duplicatePath, .gluePackage])
        #expect(asked.run == 2)

        let worklist = try Command.parse(Census.Server.CLI.self, from: ["worklist", "--database", "census.sqlite", "--run", "3"], initial: initial)
        guard case .worklist(let listed) = worklist else {
            Issue.record("\(worklist)")
            return
        }
        #expect(listed.run == 3)
        let kinds = try Command.parse(Census.Server.CLI.self, from: ["kinds", "--database", "census.sqlite"], initial: initial)
        guard case .kinds(let stood) = kinds else {
            Issue.record("\(kinds)")
            return
        }
        #expect(stood.run == 0)
        let burden = try Command.parse(Census.Server.CLI.self, from: ["burden", "--database", "census.sqlite", "--run", "4"], initial: initial)
        guard case .burden(let burdened) = burden else {
            Issue.record("\(burden)")
            return
        }
        #expect(burdened.run == 4)
    }

    @Test(arguments: [
        ["ingest", "--database", "census.sqlite"],
        ["ingest", "--database", "census.sqlite", "--root", "/tmp/a", "--tables", "/tmp/b"],
        ["ingest", "--database", "census.sqlite", "--cache", "/tmp/a"],
        ["ingest", "--database", "census.sqlite", "--root", "/tmp/a", "invented/alpha"],
        ["ingest", "--root", "/tmp/a"],
        ["fetch", "--cache", "/tmp/a"],
        ["fetch", "invented/alpha"],
        ["fetch", "--cache", "/tmp/a", "--account", "someone"],
        ["ingest", "--database", "census.sqlite", "--root", "/tmp/a", "--control", "invented"],
        ["findings", "--database", "census.sqlite", "--rule", "invented"],
        ["findings"],
        ["worklist"],
        ["worklist", "--database", "census.sqlite", "--run", "-1"],
        ["kinds"],
        ["burden"],
    ])
    func `a command that names no one thing to do is refused before it runs`(_ arguments: [Swift.String]) {
        #expect(throws: Command.Error.self) {
            _ = try Command.parse(Census.Server.CLI.self, from: arguments, initial: .tally(.init()))
        }
    }
}
