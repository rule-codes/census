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
            #expect(try await session.ingest(.sound) == .init(run: 1, stored: 10, known: 0))
            #expect(try await session.findings() == [])
            #expect(try await session.ingest(.unsound) == .init(run: 2, stored: 10, known: 0))
            #expect(try await session.findings() == Census.Run.Reading.Unsound.findings)
            #expect(try await session.findings(of: [.gluePackage], in: 1) == [])
            await session.close()
            #expect(File.System.Stat.exists(at: try File.Path(file)))
            #expect(!File.System.Stat.exists(at: try File.Path(file + "-wal")))

            let again = try await Census.Server.Session(try Census.Server.Database(file, password: nil))
            #expect(try await again.runs().map(\.name) == ["sound", "unsound"])
            #expect(try await again.tally().revisions == 20)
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
                worklist.items.prefix(4).map { JSON($0).serialize() } == [
                    #"{"rule":"package cycle","package":"swift-atoms/swift-alpha","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"swift-molecules/swift-alpha-beta"}"#,
                    #"{"rule":"package cycle","package":"swift-compositions/swift-gamma","action":"break the cycle: a package cycle is allowed only for glue behind a trait","detail":"swift-atoms/swift-alpha"}"#,
                    #"{"rule":"duplicate path","package":"swift-compositions/swift-gamma","action":"nest the type under a path the package owns, or use the owner's","detail":"Alpha.Beta"}"#,
                    #"{"rule":"layer placement","package":"swift-compositions/swift-gamma","action":"move the package down to the layer it can sit in: it needs nothing above that layer","detail":"atoms"}"#,
                ]
            )
            #expect(kinds.map { JSON($0).serialize() }.last == #"{"package":"swift-molecules/swift-alpha-delta","parent":"swift-atoms/swift-alpha","standing":"fold","round":1}"#)
            #expect(kinds.map { JSON($0).serialize() }.first == #"{"package":"swift-molecules/swift-alpha-beta","parent":"swift-atoms/swift-alpha","standing":"cycle"}"#)
            let summary = Census.Server.CLI.Worklist.summary(of: worklist, findings: findings, kinds: kinds)
            #expect(summary.first == "layer direction: 1 findings, 1 packages, 1 details")
            #expect(summary.suffix(2) == ["kinds: 2 packages: 1 fold, 1 cycle, 0 layer", "9 items in 6 packages"])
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
            await #expect(throws: Census.Server.Error.dirty(["swift-atoms/swift-alpha"])) { try await session.ingest(reading) }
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
            var command = try Command.parse(
                Census.Server.CLI.self,
                from: ["ingest", "--database", file, "--tables", tables, "--name", "invented"],
                initial: .tally(.init())
            )
            try await command.run()
            let session = try await Census.Server.Session(try Census.Server.Database(file, password: nil))
            #expect(try await session.runs().map(\.name) == ["invented"])
            #expect(try await session.findings() == Census.Run.Reading.Unsound.findings)
            await session.close()
        }
    }

    @Test func `a control organization's fleet is itself and what it says it governs, and one organization needs no list`() {
        #expect(Census.Server.Fleet.governed(by: "rule-codes", stating: []) == [])
        #expect(Census.Server.Fleet.governed(by: "invented", stating: ["alpha", "beta"]) == ["alpha", "beta"])
        #expect(Census.Server.Fleet.governed(by: "invented", stating: ["alpha", "Invented", "ALPHA", "beta"]) == ["alpha", "beta"])
    }

    @Test func `a repository is placed with the class its own metadata states, and with none when it states none or cannot be read`() {
        func node(_ name: Swift.String, _ visibility: Swift.String, archived: Bool = false, metadata: Swift.String?) -> JSON {
            let object: JSON = metadata.map { .object([("text", .string($0))]) } ?? .null
            return .object([("name", .string(name)), ("visibility", .string(visibility)), ("isArchived", .bool(archived)), ("object", object)])
        }
        let product = Census.Server.Placement.placement(node("alpha", "PUBLIC", metadata: "description: invented\nclass: product\n"), of: "invented")
        #expect(product == Census.Placement(repository: .init("invented/alpha")!, visibility: .public, archived: false, class: .product))
        let bare = Census.Server.Placement.placement(node("beta", "PRIVATE", archived: true, metadata: nil), of: "invented")
        #expect(bare == Census.Placement(repository: .init("invented/beta")!, visibility: .private, archived: true, class: nil))
        #expect(Census.Server.Placement.placement(node("gamma", "PUBLIC", metadata: "class: nothing-known\n"), of: "invented")?.class == nil)
        #expect(Census.Server.Placement.placement(node("", "PUBLIC", metadata: nil), of: "invented") == nil)
    }

    @Test func `a session answers the same over the fleet in one organization as over the fleet of today`() async throws {
        try await File.Directory.temporary { scratch in
            let session = try await Census.Server.Session(try Census.Server.Database("\(scratch.path.string)/census.sqlite", password: nil))
            #expect(try await session.ingest(.sound(in: .one)) == .init(run: 1, stored: 8, known: 0))
            #expect(try await session.findings() == [])
            #expect(try await session.ingest(.unsound(in: .one)) == .init(run: 2, stored: 8, known: 0))
            #expect(try await session.findings() == Census.Run.Reading.Unsound.findings(in: .one))
            #expect(try await session.kinds() == Census.Run.Reading.Unsound.kinds(in: .one))
            await session.close()
        }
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
