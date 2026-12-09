import Async_Fanout
import Cardinal
import Census
import Census_Inventory
import Census_Server
import Census_Test_Support
import Command
import Environment
import File_System
import File_System_Test_Support
import GitHub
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

    @Test func `a URL without a host names the server on this machine, as the user the process runs as`() throws {
        let user = try #require(Environment.read("USER"))
        let expected = PostgreSQL.Configuration(host: "localhost", user: user, database: "census")
        #expect(try Census.Server.Database("postgres:///census", password: nil) == .postgreSQL(expected))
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
                    #"{"rule":"package cycle","package":"rule-codes/alpha","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"rule-codes/alpha-beta"}"#,
                    #"{"rule":"package cycle","package":"rule-codes/alpha-beta","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"rule-codes/alpha"}"#,
                    #"{"rule":"package cycle","package":"rule-codes/gamma","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"rule-codes/alpha"}"#,
                    #"{"rule":"duplicate path","package":"rule-codes/gamma","action":"nest the type under a path the package owns, or use the owner's","detail":"Alpha.Beta"}"#,
                    #"{"rule":"class placement","package":"rule-codes/gamma","action":"state the class it can have: it needs nothing beyond that class","detail":"atom"}"#,
                ]
            )
            #expect(kinds.map { JSON($0).serialize() }.last == #"{"package":"rule-codes/alpha-delta","parent":"rule-codes/alpha","standing":"fold","round":1}"#)
            #expect(kinds.map { JSON($0).serialize() }.first == #"{"package":"rule-codes/alpha-beta","parent":"rule-codes/alpha","standing":"cycle"}"#)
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
            await #expect(throws: Census.Server.Error.dirty(["rule-codes/alpha"])) { try await session.ingest(reading) }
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

    @Test func `a repository is placed where GitHub holds it, and the listing states nothing of it`() {
        func node(_ name: Swift.String, _ visibility: Swift.String, archived: Bool = false, description: Swift.String? = nil) -> JSON {
            var fields: [(Swift.String, JSON)] = [("name", .string(name)), ("visibility", .string(visibility)), ("isArchived", .bool(archived))]
            if let description { fields.append(("description", .string(description))) }
            return .object(fields)
        }
        let alpha = Census.Server.Placement.placement(node("alpha", "PUBLIC", description: "An alpha library."), of: "invented")
        #expect(alpha == Census.Placement(repository: .init("invented/alpha")!, visibility: .public, archived: false, description: "An alpha library."))
        let beta = Census.Server.Placement.placement(node("beta", "PRIVATE", archived: true), of: "invented")
        #expect(beta == Census.Placement(repository: .init("invented/beta")!, visibility: .private, archived: true))
        #expect(Census.Server.Placement.placement(node("", "PUBLIC"), of: "invented") == nil)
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
    ])
    func `a command that names no one thing to do is refused before it runs`(_ arguments: [Swift.String]) {
        #expect(throws: Command.Error.self) {
            _ = try Command.parse(Census.Server.CLI.self, from: arguments, initial: .tally(.init()))
        }
    }
}
