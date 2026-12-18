#if Refresh && Rules
    import Byte
    import Cardinal
    import Census
    import Census_Inventory
    import Census_Rules
    import Census_Store
    import Census_Test_Support
    import Git
    import GitHub
    import HTTP_Client
    import ISO_9075_Call_Level_Interface
    import JSON
    import IETF_RFC_9110
    import SQLite
    import Synchronization
    import Tagged
    import Testing
    import Time

    @testable import Census_Refresh

    @Suite struct `Census.Refresh Tests` {
        static func source(answering status: Int = 204) -> Census.Refresh.Source {
            .init(
                control: "stack",
                http: .answered { _ in .init(status: .init(status), headers: [], content: []) },
                token: "invented"
            )
        }

        static func refresh(over database: SQLite.Database) -> Census.Refresh {
            Census.Refresh(database: database, source: source(), clock: ContinuousClock(), now: { .init(secondsSinceUnixEpoch: 1_800_000_000) }, say: { _ in })
        }

        static var fleet: Census.Run.Reading {
            var reading = Census.Run.Reading.sound
            reading.revisions.removeAll { !$0.revision.repository.id.underlying.hasPrefix("stack/") }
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

        @Test func `a reading of a rule-interfaces and of a rule-works repository is stored, and another owner's is refused`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Census.Refresh(
                database: database,
                source: .init(control: "rule-codes", http: .answered { _ in .init(status: .init(204), headers: [], content: []) }, token: "invented"),
                clock: ContinuousClock(),
                now: { .init(secondsSinceUnixEpoch: 1_800_000_000) },
                say: { _ in }
            )
            let interfaces = Census.Revision.Facts.invented(organization: "rule-interfaces", name: "amazon-s3", products: ["Amazon S3"], targets: ["Amazon S3"], types: ["Amazon"])
            let works = Census.Revision.Facts.invented(organization: "rule-works", name: "delivery", products: ["Delivery"], targets: ["Delivery"], types: ["Delivery"])
            for facts in [interfaces, works] {
                let reading = Census.Run.Reading(name: "fleet", at: .init(secondsSinceUnixEpoch: 1_795_000_000), revisions: [facts])
                _ = try await refresh.received(Census.Inventory.Document.bytes(of: .init(reading)))
            }
            #expect(Set(try await Census.Store(database).repositories()) == ["rule-interfaces/amazon-s3", "rule-works/delivery"])
            let other = Census.Revision.Facts.invented(organization: "elsewhere", name: "delivery", products: ["Delivery"], targets: ["Delivery"], types: ["Delivery"])
            let reading = Census.Run.Reading(name: "fleet", at: .init(secondsSinceUnixEpoch: 1_795_000_000), revisions: [other])
            await #expect(throws: Census.Refresh.Failure.refused("elsewhere/delivery is no repository of this census")) {
                try await refresh.received(Census.Inventory.Document.bytes(of: .init(reading)))
            }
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

        @Test func `a document is stored underived, and its run is derived after the answer`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let stored = try await Census.Refresh.store(Self.fleet, joining: .latest, within: nil, keeping: 100, holding: 2_000, on: database)
            #expect(try await database.read { connection in try Census.Query.Derived(stored.run).run(connection) } == false)
            let refresh = Census.Refresh(
                database: database,
                source: Self.source(),
                settling: .zero,
                clock: ContinuousClock(),
                now: { .init(secondsSinceUnixEpoch: 1_800_000_000) },
                say: { _ in }
            )
            let other = Census.Run.Reading(name: "other", at: Self.fleet.at, revisions: Array(Self.fleet.revisions.prefix(1)))
            let ingestion = try await refresh.received(Census.Inventory.Document.bytes(of: .init(other)))
            await refresh.deriving?.value
            #expect(try await database.read { connection in try Census.Query.Derived(ingestion.run).run(connection) })
            let derived = try await Census.Rules(database).work(in: ingestion.run)
            try await database.write { connection in try Census.Query.Clearing().run(connection) }
            let live = try await Census.Rules(database).work(in: ingestion.run)
            #expect(derived.findings == live.findings)
            #expect(derived.depths == live.depths)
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
            let held = Census.Refresh.Held(reader: 3, heads: ["stack/alpha": "a", "stack/beta": "b"])
            let pushed: [Census.Repository.ID: String] = ["Stack/Alpha": "a", "stack/beta": "c", "stack/gamma": "d"]
            #expect(Census.Refresh.Held.moved(among: pushed, beyond: held) == ["stack/beta", "stack/gamma"])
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
                 "results": [{"owner": "stack", "name": "\#(name)", "sha": "000000000000000000000000000000000000000a", "state": "red", "detail": "its tests fail"}]}
                """#.utf8
            )
        }

        @Test func `a sweep's record is kept as checks of the control organization's repositories`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.swept(Self.record("alpha")) == .init(checks: 1, lint: 0, results: 1))
            let checks = try await Census.Store(database).checks()
            #expect(checks.map(\.repository) == ["stack/alpha"])
            #expect(checks.map(\.kind) == [.macos])
            #expect(checks.map(\.state) == [.red])
            #expect(try await refresh.swept(Self.record("alpha", finished: "2026-01-01T00:00:00Z")) == .init(checks: 0, lint: 0))
            #expect(try await Census.Store(database).runs().isEmpty)
        }

        static func harness(_ name: String, verdict: String, started: String = "2026-01-02T04:05:06Z") -> [UInt8] {
            Array(
                #"""
                {"tool": "fix", "run": "https://invented.example/runs/2", "rule": "r", "started": "\#(started)",
                 "repositories": [{"owner": "stack", "name": "\#(name)", "sha": "000000000000000000000000000000000000000a",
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
            #expect(results.map(\.repository) == ["stack/alpha"])
            #expect(results.map(\.verdict) == ["kept"])
            #expect(results.map(\.before) == [12])
            #expect(results.map(\.after) == [6])
            #expect(try await refresh.harnessed(Self.harness("private", verdict: "kept")) == 1)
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
            #expect(try await refresh.interfaced(Self.interface("stack/alpha")) == 2)
            let interface = try #require(try await Census.Store(database).interface(repository: "stack/alpha"))
            #expect(interface.symbols.map(\.name) == ["Alpha", "Alpha.run()"])
            #expect(interface.symbols.map(\.conformances) == [["Swift.Sendable"], []])
            #expect(interface.platform == "linux")
            #expect(try await refresh.interfaced(Self.interface("stack/private")) == 2)
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.interfaced(Array(#"{"repository": "stack/alpha"}"#.utf8)) }
        }

        static func report(_ repository: String, _ lines: String) -> [UInt8] {
            Array(
                #"""
                {"repository": "\#(repository)", "sha": "000000000000000000000000000000000000000b", "platform": "linux",
                 "run": "https://invented.example/runs/4", "started": "2026-01-02T04:05:06Z", "lines": [\#(lines)]}
                """#.utf8
            )
        }

        static let coverage = """
            {"target": "Alpha", "function": "Alpha.run()", "file": "Sources/Alpha/Alpha.swift", "line": 3, "count": 2, "state": "executed"},
            {"target": "Alpha", "function": "Alpha.stop()", "file": "Sources/Alpha/Alpha.swift", "line": 9, "count": 0, "state": "never executed"},
            {"target": "Alpha", "declaration": "Alpha.metal", "state": "absent"},
            {"package": "alpha", "state": "red", "functions": 2, "executed": 1, "never executed": 1, "absent": 1,
             "lines": 12, "lines executed": 8, "tests passed": true}
            """

        static let conformances = """
            {"target": "Alpha", "type": "Alpha", "conformance": "Sendable", "state": "declared", "frozen": false, "generic": false, "finding": "declared and inferred"},
            {"target": "Alpha", "type": "Alpha", "conformance": "Hashable", "state": "missing", "frozen": false, "generic": false, "finding": "possible and missing"},
            {"target": "Alpha", "type": "Alpha.Pack", "state": "unknown", "message": "a type on its path has a value generic or a pack"},
            {"package": "alpha", "state": "red", "types": 2, "possible and missing": 1, "declared and inferred": 1, "unknown": 1, "absent": 0}
            """

        static let unused = """
            {"module": "Alpha", "symbol": "Alpha", "kind": "struct", "word": "Alpha", "state": "used", "dependents": ["stack/beta"]},
            {"module": "Alpha", "symbol": "Alpha.stop()", "kind": "method", "word": "stop", "state": "unused", "dependents": []},
            {"package": "alpha", "dependents": ["stack/beta"], "symbols": 2, "unused symbols": 1, "names": 2, "unused names": 1}
            """

        @Test func `a coverage record is kept as the repository's coverage`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.covered(Self.report("stack/alpha", Self.coverage)) == 3)
            let coverage = try #require(try await Census.Store(database).coverage(repository: "stack/alpha"))
            #expect(coverage.state == .red)
            #expect(coverage.functions.map(\.state) == [.executed, .never, .absent])
            #expect(coverage.functions.map(\.name) == ["Alpha.run()", "Alpha.stop()", "Alpha.metal"])
            #expect((coverage.lines.total, coverage.lines.executed, coverage.passed) == (12, 8, true))
            #expect(JSON(coverage)["never executed"] == .number(1))
            #expect(try await refresh.covered(Self.report("stack/private", Self.coverage)) == 3)
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.covered(Self.report("stack/alpha", "")) }
        }

        @Test func `a conformances record is kept as the repository's conformances`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.conformed(Self.report("stack/alpha", Self.conformances)) == 3)
            let conformances = try #require(try await Census.Store(database).conformances(repository: "stack/alpha"))
            #expect(conformances.state == .red)
            #expect(conformances.types == 2)
            #expect(conformances.findings.map(\.conformance) == ["Sendable", "Hashable"])
            #expect(conformances.unknown == 1)
            #expect(conformances.answers.last?.conformance.isEmpty == true)
            #expect(try await refresh.conformed(Self.report("stack/private", Self.conformances)) == 3)
        }

        @Test func `an unused record is kept as the repository's unused names`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.unused(Self.report("stack/alpha", Self.unused)) == 2)
            let unused = try #require(try await Census.Store(database).unused(repository: "stack/alpha"))
            #expect(unused.dependents == ["stack/beta"])
            #expect(unused.unused.map(\.name) == ["Alpha.stop()"])
            #expect(unused.names.unused == ["stop"])
            #expect(try await refresh.unused(Self.report("stack/private", Self.unused)) == 2)
        }

        static func large(_ count: Int, named: String = "stack") -> [UInt8] {
            func sha(_ n: Int) -> String { String(repeating: "0", count: 40 - String(n, radix: 16).count) + String(n, radix: 16) }
            var results = (0..<count).map { #"{"name": "\#(named)/r\#($0)", "sha": "\#(sha($0 + 1))", "state": "\#($0 % 3 == 0 ? "red" : "green")", "detail": "d", "test_seconds": \#($0)}"# }
            results.append(#"{"name": "\#(named)/r0", "sha": "\#(sha(1))", "state": "green", "detail": "again", "test_seconds": 7}"#)
            let lint = (0..<count).map {
                #"{"name": "\#(named)/r\#($0)", "sha": "\#(sha($0 + 1))", "measured": true, "findings": {"swiftlint": \#($0 % 4)}, "rules": [{"tool": "swiftlint", "rule": "line_length", "severity": "warning", "findings": \#($0 % 4)}]}"#
            }
            let allocations = (0..<count).filter { $0 % 10 == 0 }.map {
                #"{"name": "\#(named)/r\#($0)", "sha": "\#(sha($0 + 1))", "state": "green", "detail": "", "lines": [{"target": "T", "call": "T.f()", "count": 1, "expected": 1}]}"#
            }
            let hops = (0..<count).filter { $0 % 7 == 0 }.map {
                #"{"name": "\#(named)/r\#($0)", "sha": "\#(sha($0 + 1))", "state": "green", "detail": "", "functions": 9, "switches": 3, "spawns": 1, "unknown": 2, "neither": 3}"#
            }
            return Array(
                #"""
                {"platform": "linux", "run": "https://invented.example/runs/large", "finished": "2026-01-02T04:05:06Z",
                 "results": [\#(results.joined(separator: ","))],
                 "lint": {"results": [\#(lint.joined(separator: ","))]},
                 "allocations": [\#(allocations.joined(separator: ","))],
                 "hops": [\#(hops.joined(separator: ","))]}
                """#.utf8
            )
        }

        @Test func `a sweep read part by part leaves what the whole sweep leaves`() async throws {
            let bytes = Self.large(250)
            let streamed = try SQLite.Database()
            let whole = try SQLite.Database()
            try await Census.Store(streamed).install()
            try await Census.Store(whole).install()
            let recorded = try await Self.refresh(over: streamed).swept(bytes)
            let sweep = try Census.Sweep(parsing: bytes, organization: "stack")
            #expect(try await Census.Store(whole).record(sweep) == recorded)
            #expect(recorded.results == 250)
            for store in [Census.Store(streamed), Census.Store(whole)] {
                #expect(try await store.results(repository: "stack/r0").map(\.testSeconds) == [7])
            }
            let a = Census.Store(streamed)
            let b = Census.Store(whole)
            #expect(try await a.checks() == b.checks())
            #expect(try await a.lint() == b.lint())
            #expect(try await a.counts() == b.counts())
            #expect(try await a.sweeps().map(\.results) == [251])
            #expect(try await a.sweeps().map(\.red) == b.sweeps().map(\.red))
            #expect(try await a.signals() == b.signals())
            #expect(try await a.results(repository: "stack/r249") == b.results(repository: "stack/r249"))
            #expect(try await a.days(repository: "stack/r3") == b.days(repository: "stack/r3"))
        }

        @Test func `a sweep that names a repository of another owner writes nothing, however late it is named`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            var bytes = Self.large(150)
            let late = Array(#"{"name": "elsewhere/x", "sha": "000000000000000000000000000000000000000a", "state": "red", "detail": ""},"#.utf8)
            let marker = Array(#""hops": ["#.utf8)
            let start = try #require(bytes.indices.first { bytes[$0...].starts(with: marker) })
            bytes.insert(contentsOf: late, at: start + marker.count)
            await #expect(throws: Census.Refresh.Failure.refused("elsewhere/x is no repository of this census")) {
                try await Self.refresh(over: database).swept(bytes)
            }
            #expect(try await Census.Store(database).checks().isEmpty)
            #expect(try await Census.Store(database).sweeps().isEmpty)
        }

        @Test func `a sweep that names a private repository is recorded like any other, and no sweep is not`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            #expect(try await refresh.swept(Self.record("private")) == .init(checks: 1, lint: 0, results: 1))
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.swept(Array("not json".utf8)) }
            await #expect(throws: Census.Refresh.Failure.self) {
                try await refresh.swept(Array(#"{"platform": "solaris", "run": "r", "finished": "2026-01-02T04:05:06Z"}"#.utf8))
            }
            #expect(try await Census.Store(database).checks().map(\.repository) == ["stack/private"])
        }

        static func plan(_ names: [String], run: String = "https://github.com/stack/.github/actions/runs/123") -> [UInt8] {
            let tests = names.map { "\"\($0)\"" }.joined(separator: ",")
            let owners = names.map { "\"\($0)\":\"stack\"" }.joined(separator: ",")
            return Array(
                #"""
                {"kind":"linux","run":"\#(run)","started":"2026-12-11T17:19:04Z","owners":{\#(owners)},"parts":[{"id":"linux-1","tested":[\#(tests)]}]}
                """#.utf8
            )
        }

        static func posting(_ body: [UInt8], to target: IETF.RFC.`9110`.Target?, signedWith secret: String) throws -> Census.Refresh.Request {
            var headers = IETF.RFC.`9110`.Message.Headers()
            headers.append(try .init(name: Census.Refresh.Hook.signature, value: Census.Refresh.Hook.signature(of: body, secret: secret)))
            return .init(method: .post, target: try #require(target), headers: headers, content: body.map { Byte(bitPattern: $0) })
        }

        @Test func `a sweep's plan is kept until its record arrives`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            let plan = try await refresh.planned(Self.plan(["absorption", "byte"]))
            #expect(plan.kind == .linux)
            #expect(plan.parts == [.init(id: "linux-1", repositories: ["stack/absorption", "stack/byte"])])
            #expect(try await Census.Sweep.Plan.running(since: .init(secondsSinceUnixEpoch: 0), in: database) == [plan])
        }

        @Test func `a document that is no plan is not kept`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            await #expect(throws: Census.Refresh.Failure.self) { try await refresh.planned(Array("not json".utf8)) }
            await #expect(throws: Census.Refresh.Failure.self) {
                try await refresh.planned(Array(#"{"kind": "linux", "run": "r", "started": "yesterday"}"#.utf8))
            }
            #expect(try await Census.Sweep.Plan.running(since: .init(secondsSinceUnixEpoch: 0), in: database).isEmpty)
        }

        @Test func `the plans hook keeps a signed plan, and refuses a wrong signature`() async throws {
            let database = try SQLite.Database()
            try await Census.Store(database).install()
            let refresh = Self.refresh(over: database)
            let (woken, wake) = AsyncStream<Void>.makeStream()
            let body = Self.plan(["absorption", "byte"])
            let forged = try Self.posting(body, to: Census.Refresh.Hook.plans, signedWith: "other")
            #expect(await refresh.answer(forged, readers: "secret", onIngested: { wake.yield() })?.status == .unauthorized)
            #expect(try await Census.Sweep.Plan.running(since: .init(secondsSinceUnixEpoch: 0), in: database).isEmpty)
            let signed = try Self.posting(body, to: Census.Refresh.Hook.plans, signedWith: "secret")
            let answer = await refresh.answer(signed, readers: "secret", onIngested: { wake.yield() })
            #expect(answer?.status == .created)
            #expect(answer?.content == Census.Refresh.json(.created, .object([("parts", .number(1)), ("repositories", .number(2))])).content)
            wake.finish()
            var wakes = 0
            for await _ in woken { wakes += 1 }
            #expect(wakes == 1)
            #expect(try await Census.Sweep.Plan.running(since: .init(secondsSinceUnixEpoch: 0), in: database).count == 1)
        }

        static func summary(_ id: Swift.Int, _ name: Swift.String, archived: Bool = false, disabled: Bool = false, visibility: Swift.String = "public") -> Swift.String {
            #"{"id":\#(id),"name":"\#(name)","archived":\#(archived),"disabled":\#(disabled),"fork":false,"visibility":"\#(visibility)"}"#
        }

        @Test func `the fleet is each repository of its owners once, public or private, without the archived and the disabled`() async throws {
            let source = Census.Refresh.Source(
                control: "stack",
                owners: [],
                http: .answered { request in
                    let target = request.target.reference ?? ""
                    if target.hasSuffix("/orgs/stack/repos?type=all&per_page=100&page=1") {
                        let body = "[\(Self.summary(1, "alpha")),\(Self.summary(2, "beta", archived: true)),\(Self.summary(3, "gamma", visibility: "private"))]"
                        let link = #"<https://api.github.com/organizations/9/repos?type=all&per_page=100&page=2>; rel="next""#
                        let field = IETF.RFC.`9110`.Field(name: .init(unchecked: "Link"), value: .init(unchecked: link))
                        return .init(status: .init(200), headers: [field], content: [Byte](utf8: body))
                    }
                    if target.hasSuffix("/orgs/stack/repos?type=all&per_page=100&page=2") {
                        let body = "[\(Self.summary(1, "alpha")),\(Self.summary(4, "delta", disabled: true)),\(Self.summary(5, "epsilon"))]"
                        return .init(status: .init(200), headers: [], content: [Byte](utf8: body))
                    }
                    return .init(status: .init(404), headers: [], content: [Byte](utf8: #"{"message":"Not Found"}"#))
                },
                token: "invented"
            )
            #expect(try await Census.Refresh.listing(source).map(\.description) == ["stack/alpha", "stack/gamma", "stack/epsilon"])
        }

        @Test func `the reader is started by one request GitHub answers with 204`() async throws {
            try await Census.Refresh.start(Self.source())
            await #expect(throws: Census.Refresh.Failure.start("GitHub answered 404")) { try await Census.Refresh.start(Self.source(answering: 404)) }
        }

        final class Sent: Sendable {
            let dispatches = Mutex<Int>(0)
        }

        static func refresh(listing runs: String, sent: Sent) throws -> Census.Refresh {
            let source = Census.Refresh.Source(
                control: "stack",
                http: .answered { request in
                    guard request.method == .post else { return .init(status: .init(200), headers: [], content: [Byte](utf8: runs)) }
                    sent.dispatches.withLock { $0 += 1 }
                    return .init(status: .init(204), headers: [], content: [])
                },
                token: "invented"
            )
            return Census.Refresh(database: try SQLite.Database(), source: source, clock: ContinuousClock(), now: { .init(secondsSinceUnixEpoch: 1_800_000_000) }, say: { _ in })
        }

        @Test func `the reader is not started again while a run of it waits, and is started while one only goes`() async throws {
            let waiting = Sent()
            await (try Self.refresh(listing: #"{"workflow_runs": [{"id": 1, "status": "in_progress"}, {"id": 2, "status": "queued"}]}"#, sent: waiting)).start()
            #expect(waiting.dispatches.withLock { $0 } == 0)
            let going = Sent()
            await (try Self.refresh(listing: #"{"workflow_runs": [{"id": 1, "status": "in_progress"}, {"id": 2, "status": "completed"}]}"#, sent: going)).start()
            #expect(going.dispatches.withLock { $0 } == 1)
            let unknown = Sent()
            await (try Self.refresh(listing: "no list", sent: unknown)).start()
            #expect(unknown.dispatches.withLock { $0 } == 1)
        }
    }
#endif
