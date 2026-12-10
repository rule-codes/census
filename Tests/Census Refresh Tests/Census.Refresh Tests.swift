#if Refresh && Rules
    import Cardinal
    import Census
    import Census_Inventory
    import Census_Store
    import Census_Test_Support
    import Git
    import GitHub
    import HTTP_Client
    import ISO_9075_Call_Level_Interface
    import JSON
    import IETF_RFC_9110
    import SQLite
    import Tagged
    import Testing
    import Time

    @testable import Census_Refresh

    @Suite struct `Census.Refresh Tests` {
        static func source(answering status: Int = 204) -> Census.Refresh.Source {
            .init(
                control: "rule-codes",
                http: .answered { _ in .init(status: .init(status), headers: [], content: []) },
                token: "invented",
                hidden: ["rule-codes/hidden"]
            )
        }

        static func refresh(over database: SQLite.Database) -> Census.Refresh {
            Census.Refresh(database: database, source: source(), clock: ContinuousClock(), now: { .init(secondsSinceUnixEpoch: 1_800_000_000) }, say: { _ in })
        }

        static var fleet: Census.Run.Reading {
            var reading = Census.Run.Reading.sound
            reading.revisions.removeAll { !$0.revision.repository.id.underlying.hasPrefix("rule-codes/") }
            return reading
        }

        static func pushed(_ reading: Census.Run.Reading) -> [Census.Repository.ID: String] {
            Dictionary(reading.revisions.map { ($0.revision.repository.id, $0.revision.commit.rawValue) }, uniquingKeysWith: { first, _ in first })
        }

        @Test func `a run a refresh stores leaves only the runs it keeps`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            for _ in 0..<3 {
                _ = try await Census.Refresh.store(.sound, carrying: false, within: nil, keeping: 2, holding: 1_000, on: database)
            }
            #expect(try await Census.Store(database).runs().map(\.id.underlying) == [2, 3])
        }

        @Test func `documents received are stored as runs that carry the others, until nothing has moved`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            let reading = Self.fleet
            let pushed = Self.pushed(reading)
            #expect(pushed.count > 2)
            #expect(Census.Refresh.Held.moved(among: pushed, beyond: try await refresh.held()).count == pushed.count)
            for part in Census.Run.Reading.parts(of: reading, holding: 2) {
                _ = try await refresh.received(Census.Inventory.Document.bytes(of: .init(part)))
            }
            let held = try await refresh.held()
            #expect(Census.Refresh.Held.moved(among: pushed, beyond: held) == [])
            #expect(try await Census.Store(database).runs().map(\.name) == [reading.name])
            #expect(Census.Refresh.Held(parsing: Array(JSON(held).serialize().utf8)) == held)
            #expect(Set(try await Census.Store(database).repositories()) == Set(pushed.keys))
            let whole = try SQLite.Database()
            try await Census.Store(whole).install()
            _ = try await Census.Store(whole).ingest(reading)
            #expect(try await Census.Store(database).tally() == Census.Store(whole).tally())
        }

        @Test func `documents that name no reading are a run each, each carrying the others`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            let reading = Self.fleet
            let parts = Census.Run.Reading.parts(of: reading, holding: 2)
            for part in parts {
                let document = Census.Inventory.Document(reader: Census.Revision.Facts.version, tables: .init(part))
                _ = try await refresh.received(Census.Inventory.Document.bytes(of: document))
            }
            #expect(try await Census.Store(database).runs().count == parts.count)
            #expect(Set(try await Census.Store(database).repositories()) == Set(Self.pushed(reading).keys))
        }

        @Test func `a document sent twice is stored once`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            let reading = Self.fleet
            let parts = Census.Run.Reading.parts(of: reading, holding: 2)
            for part in parts + parts {
                _ = try await refresh.received(Census.Inventory.Document.bytes(of: .init(part)))
            }
            let whole = try SQLite.Database()
            try await Census.Store(whole).install()
            _ = try await Census.Store(whole).ingest(reading)
            #expect(try await Census.Store(database).runs().count == 1)
            #expect(try await Census.Store(database).tally() == Census.Store(whole).tally())
            #expect(Set(try await Census.Store(database).repositories()) == Set(Self.pushed(reading).keys))
        }

        @Test func `a document not stored within the deadline stores nothing`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Census.Refresh(
                database: database,
                source: Self.source(),
                deadline: .zero,
                clock: ContinuousClock(),
                now: { .init(secondsSinceUnixEpoch: 1_800_000_000) },
                say: { _ in }
            )
            await #expect(throws: Census.Refresh.Failure.self) {
                try await refresh.received(Census.Inventory.Document.bytes(of: .init(Self.fleet)))
            }
            #expect(try await Census.Store(database).runs().isEmpty)
            #expect(try await Census.Store(database).tally() == Census.Tally())
        }

        @Test func `a cancelled store is rolled back`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            await #expect(throws: ISO.`9075`.Error.self) {
                try await withThrowingTaskGroup(of: Census.Run.Ingestion.self) { group in
                    group.cancelAll()
                    group.addTask {
                        try await Census.Refresh.store(Self.fleet, joining: .latest, within: nil, keeping: 100, holding: 2_000, on: database)
                    }
                    return try await group.next()
                }
            }
            #expect(try await Census.Store(database).runs().isEmpty)
        }

        @Test func `a repository pushed since is the only one that moved`() async throws {
            let held = Census.Refresh.Held(reader: 3, heads: ["rule-codes/alpha": "a", "rule-codes/beta": "b"])
            let pushed: [Census.Repository.ID: String] = ["Rule-Codes/Alpha": "a", "rule-codes/beta": "c", "rule-codes/gamma": "d"]
            #expect(Census.Refresh.Held.moved(among: pushed, beyond: held) == ["rule-codes/beta", "rule-codes/gamma"])
        }

        @Test func `a document of another reader, of another fleet or of no reading is not stored`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            let other = Census.Inventory.Document(reader: .init(Census.Revision.Facts.version.underlying + 1), tables: .init(Self.fleet))
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.received(Census.Inventory.Document.bytes(of: other)) }
            let elsewhere = Census.Run.Reading(
                name: "elsewhere",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [.invented(organization: "invented", name: "alpha", class: .atom, products: ["Alpha"], targets: ["Alpha"], types: [])]
            )
            await #expect(throws: Census.Refresh.Failure.self) {
                try await refresh.received(Census.Inventory.Document.bytes(of: .init(elsewhere)))
            }
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.received(Array("not json".utf8)) }
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.received(Array(#"{"reader":\#(Census.Revision.Facts.version.underlying)}"#.utf8)) }
            #expect(try await Census.Store(database).runs().isEmpty)
        }

        static func record(_ name: String, finished: String = "2026-01-02T04:05:06Z") -> [UInt8] {
            Array(
                #"""
                {"platform": "macos", "run": "https://invented.example/runs/1", "finished": "\#(finished)",
                 "results": [{"name": "\#(name)", "sha": "000000000000000000000000000000000000000a", "state": "red", "detail": "its tests fail"}]}
                """#.utf8
            )
        }

        @Test func `a sweep's record is kept as checks of the control organization's repositories`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.swept(Self.record("alpha")) == .init(checks: 1, lint: 0, results: 1))
            let checks = try await Census.Store(database).checks()
            #expect(checks.map(\.repository) == ["rule-codes/alpha"])
            #expect(checks.map(\.kind) == [.macos])
            #expect(checks.map(\.state) == [.red])
            #expect(try await refresh.swept(Self.record("alpha", finished: "2026-01-01T00:00:00Z")) == .init(checks: 0, lint: 0))
            #expect(try await Census.Store(database).runs().isEmpty)
        }

        static func harness(_ name: String, verdict: String, started: String = "2026-01-02T04:05:06Z") -> [UInt8] {
            Array(
                #"""
                {"tool": "fix", "run": "https://invented.example/runs/2", "rule": "r", "started": "\#(started)",
                 "repositories": [{"name": "\#(name)", "sha": "000000000000000000000000000000000000000a",
                                   "verdict": "\#(verdict)", "reason": "built and tested", "before": 12, "after": 6}]}
                """#.utf8
            )
        }

        @Test func `a harness record keeps the latest result of each repository and tool`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.harnessed(Self.harness("alpha", verdict: "kept")) == 1)
            #expect(try await refresh.harnessed(Self.harness("alpha", verdict: "discarded", started: "2026-01-01T00:00:00Z")) == 0)
            let results = try await Census.Store(database).harness()
            #expect(results.map(\.repository) == ["rule-codes/alpha"])
            #expect(results.map(\.verdict) == ["kept"])
            #expect(results.map(\.before) == [12])
            #expect(results.map(\.after) == [6])
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.harnessed(Self.harness("hidden", verdict: "kept")) }
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.harnessed(Array(#"{"run": "r"}"#.utf8)) }
        }

        static func interface(_ repository: String) -> [UInt8] {
            Array(
                #"""
                {"repository": "\#(repository)", "sha": "000000000000000000000000000000000000000a", "platform": "linux",
                 "run": "https://invented.example/runs/3", "started": "2026-01-02T04:05:06Z",
                 "modules": [{"module": "Alpha", "symbols": [
                   {"kind": "struct", "name": "Alpha", "declaration": "struct Alpha", "conformances": ["Swift.Sendable"]},
                   {"kind": "method", "name": "Alpha.run()", "declaration": "func run()", "conformances": []}]}]}
                """#.utf8
            )
        }

        @Test func `an interface record is kept as the repository's interface`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.interfaced(Self.interface("rule-codes/alpha")) == 2)
            let interface = try #require(try await Census.Store(database).interface(repository: "rule-codes/alpha"))
            #expect(interface.symbols.map(\.name) == ["Alpha", "Alpha.run()"])
            #expect(interface.symbols.map(\.conformances) == [["Swift.Sendable"], []])
            #expect(interface.platform == "linux")
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.interfaced(Self.interface("rule-codes/hidden")) }
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.interfaced(Array(#"{"repository": "rule-codes/alpha"}"#.utf8)) }
        }

        @Test func `a sweep that names a hidden repository, or no sweep, is not recorded`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.swept(Self.record("hidden")) }
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.swept(Array("not json".utf8)) }
            await #expect(throws: Census.Refresh.Failure.self) {
                try await refresh.swept(Array(#"{"platform": "solaris", "run": "r", "finished": "2026-01-02T04:05:06Z"}"#.utf8))
            }
            #expect(try await Census.Store(database).checks().isEmpty)
        }

        @Test func `the reader is started by one request GitHub answers with 204`() async throws {
            try await Census.Refresh.start(Self.source())
            await #expect(throws: Census.Refresh.Failure.start("GitHub answered 404")) { try await Census.Refresh.start(Self.source(answering: 404)) }
        }
    }
#endif
