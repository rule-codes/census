#if Inventory
    import Census
    import Census_Inventory
    import GitHub
    import IETF_RFC_3339
    import JSON
    import Path
    import Testing

    @Suite(.timeLimit(.minutes(1))) struct `Census.Sweep.Work Tests` {
        static func work(probe: Bool = false, partial: Bool = false) throws -> Census.Sweep.Work {
            func json(_ text: String) throws -> JSON { try JSON.parse(text) }
            return .init(
                platform: "linux",
                probe: probe,
                partial: partial,
                run: "https://invented.example/runs/7",
                started: "2026-01-02T03:00:00Z",
                finished: "2026-01-02T04:05:06Z",
                rule: "000000000000000000000000000000000000000e",
                plan: try json(
                    #"{"parts": [{"id": "linux-1", "tested": ["beta", "alpha"], "members": ["alpha", "beta", "delta"], "files": 30}, {"id": "linux-2", "tested": ["gamma"], "members": ["gamma"], "files": 5}]}"#
                ),
                heads: [
                    try json(#"{"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a"}"#),
                    try json(#"{"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b"}"#),
                    try json(#"{"owner": "stack", "name": "gamma", "sha": "000000000000000000000000000000000000000c"}"#),
                ],
                results: [
                    try json(#"{"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "red", "detail": "its tests fail", "part": "linux-1"}"#),
                    try json(
                        #"{"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": "", "part": "linux-1", "tests": 4, "test_seconds": 1}"#
                    ),
                ],
                timings: [try json(#"{"part": "linux-1", "build_seconds": 100, "rounds": 1, "test_seconds": 20}"#)],
                toolchains: [
                    try json(#"{"part": "linux-2", "swift": "", "image": ""}"#),
                    try json(#"{"part": "linux-1", "swift": "Swift version 6.4.3", "image": "swift@sha256:00"}"#),
                ],
                jobs: [
                    .init(
                        name: "sweep / Heads and parts",
                        queued: try .init("2026-01-02T03:00:00Z"),
                        started: try .init("2026-01-02T03:00:01Z"),
                        completed: try .init("2026-01-02T03:01:00Z"),
                        conclusion: .success,
                        runner: "r1"
                    ),
                    .init(
                        name: "sweep / Part (linux-1)",
                        queued: try .init("2026-01-02T03:01:00Z"),
                        started: try .init("2026-01-02T03:02:00Z"),
                        completed: try .init("2026-01-02T03:30:00Z"),
                        conclusion: .success,
                        runner: "r2"
                    ),
                ],
                lint: [
                    try json(#"{"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "measured": false, "detail": "not fetched"}"#),
                    try json(
                        #"{"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "measured": true, "package_status": 0, "findings": {"swift-format": 2, "swift-linter": 5, "swiftlint": 0}}"#
                    ),
                ]
            )
        }

        @Test func `the record holds every tested repository, its counts, parts and lint, and the census reads it`() throws {
            let record = JSON(record: try Self.work())
            let results = record["results"].array ?? []
            #expect(results.map { String($0["name"]) } == ["alpha", "beta", "gamma"])
            #expect(results.map { String($0["state"]) } == ["green", "red", "notrun"])
            #expect(String(results[2]["detail"]) == "its part (linux-2) ended without a result")
            #expect(String(record["counts"].serialize()) == #"{"green":1,"notrun":1,"red":1}"#)
            #expect(String(record["swift"]) == "Swift version 6.4.3")
            #expect(String(record["image"]) == "swift@sha256:00")
            #expect(record["jobs"].array?.map { String($0["part"]) } == ["", "linux-1"])
            let parts = record["parts"].array ?? []
            #expect(Int(parts[0]["tested"]) == 2)
            #expect(Int(parts[0]["members"]) == 3)
            #expect(Int(parts[0]["build_seconds"]) == 100)
            #expect(String(parts[0]["started"]) == "2026-01-02T03:02:00Z")
            #expect(parts[0]["part"].isNull)
            #expect(parts[1]["started"].isNull)
            #expect(Int(record["lint"]["measured"]) == 1)
            #expect(Int(record["lint"]["findings"]) == 7)
            #expect(Int(record["lint"]["package_failed"]) == 1)

            let sweep = try Census.Sweep(parsing: Array(record.serialize().utf8), organization: "stack")
            #expect(sweep.results.map(\.repository) == ["stack/alpha", "stack/beta"])
            #expect(sweep.rule == "000000000000000000000000000000000000000e")
            #expect(sweep.jobs.first { $0.part == "linux-1" }?.started != nil)
            #expect(sweep.lint.filter(\.measured).map(\.findings) == [5, 2, 0])
        }

        @Test func `a record whose members come in any order reads as the same sweep`() throws {
            let record = JSON(record: try Self.work())
            let members = try #require(record.object).map { ($0.key, $0.value) }
            let reversed = JSON.object(members.reversed())
            let forward = try Census.Sweep(parsing: Array(record.serialize().utf8), organization: "stack")
            let backward = try Census.Sweep(parsing: Array(reversed.serialize().utf8), organization: "stack")
            #expect(backward == forward)
            #expect(backward.lint.filter(\.measured).map(\.findings) == [5, 2, 0])
        }

        @Test func `the state takes the heads, the green repositories and the lint, and keeps what it held`() throws {
            let held = try JSON.parse(#"{"heads": {"old": "1"}, "green": {"old": {"sha": "1", "run": "r0"}}, "record": "x"}"#)
            let state = JSON(state: held, after: try Self.work(), record: "records/linux/a.json")
            #expect(state.object?.map(\.key) == ["heads", "green", "record", "started", "lint"])
            #expect(state["heads"].object?.map(\.key) == ["alpha", "beta", "gamma"])
            #expect(String(state["record"]) == "records/linux/a.json")
            #expect(state["green"].object?.map(\.key) == ["old", "alpha"])
            #expect(String(state["lint"]["alpha"]) == "000000000000000000000000000000000000000a 000000000000000000000000000000000000000e")
        }

        @Test func `the record holds the interface, coverage, conformances and settings lines, each read as a check of its kind`() throws {
            var work = try Self.work()
            func line(_ state: String, _ detail: String) throws -> JSON {
                try JSON.parse(#"{"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "\#(state)", "detail": "\#(detail)"}"#)
            }
            work.interface = [try line("green", "41 symbols")]
            work.coverage = [try line("red", "3 of 40 functions never ran")]
            work.conformances = [try line("excepted", "no public value type")]
            work.settings = [try line("red", "tags not protected")]
            let record = JSON(record: work)
            #expect(record["settings"].array?.map { String($0["detail"]) } == ["tags not protected"])
            let sweep = try Census.Sweep(parsing: Array(record.serialize().utf8), organization: "stack")
            #expect(sweep.gates.map(\.kind) == [.interface, .coverage, .conformances, .settings])
            #expect(sweep.gates.map(\.state) == [.green, .red, .excepted, .red])
            #expect(sweep.gates.map(\.detail) == ["41 symbols", "3 of 40 functions never ran", "no public value type", "tags not protected"])
        }

        @Test func `the record holds each readme line, and the census reads it as a check of kind readme`() throws {
            var work = try Self.work()
            work.readme = [
                try JSON.parse(
                    #"{"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "red", "detail": "3 findings", "README-GENERATED": 2, "README-PROTOCOL-LAW": "not measured", "README-LAW-BULLET": 1}"#
                ),
                try JSON.parse(
                    #"{"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": "", "README-GENERATED": 0, "README-PROTOCOL-LAW": 0, "README-LAW-BULLET": 0}"#
                ),
            ]
            let record = JSON(record: work)
            #expect(record["readme"].array?.map { String($0["name"]) } == ["alpha", "beta"])
            #expect(String(record["readme"].array?.last?["README-PROTOCOL-LAW"] ?? .null) == "not measured")
            let sweep = try Census.Sweep(parsing: Array(record.serialize().utf8), organization: "stack")
            #expect(sweep.gates.map(\.kind) == [.readme, .readme])
            #expect(sweep.gates.map(\.repository) == ["stack/alpha", "stack/beta"])
            #expect(sweep.gates.map(\.state) == [.green, .red])
            #expect(sweep.gates.map(\.detail) == ["", "3 findings"])
        }

        @Test func `the state keeps the key of each hop count made, and the keys it held`() throws {
            var work = try Self.work()
            work.hops = [
                try JSON.parse(#"{"owner": "stack", "name": "alpha", "sha": "a", "key": "Xcode 27.2 a 00", "state": "green", "functions": 1, "switches": 0, "spawns": 0, "unknown": 0, "neither": 1}"#),
                try JSON.parse(#"{"owner": "stack", "name": "beta", "sha": "b", "key": "Xcode 27.2 b 00", "state": "notrun", "detail": "not built in release"}"#),
            ]
            let held = try JSON.parse(#"{"heads": {}, "green": {}, "hops": {"old": "Xcode 27.1 o 00"}}"#)
            let state = JSON(state: held, after: work, record: "f")
            #expect(state["hops"].object?.map(\.key) == ["old", "alpha"])
            #expect(String(state["hops"]["alpha"]) == "Xcode 27.2 a 00")
        }

        @Test func `a partial sweep keeps the last heads, and a probe changes nothing`() throws {
            let held = try JSON.parse(#"{"heads": {"old": "1"}, "green": {}}"#)
            let partial = JSON(state: held, after: try Self.work(partial: true), record: "f")
            #expect(partial["heads"].object?.map(\.key) == ["old"])
            #expect(partial["started"].isNull)
            #expect(partial["green"].object?.map(\.key) == ["alpha"])
            let probe = JSON(state: held, after: try Self.work(probe: true), record: "f")
            #expect(probe.serialize() == held.serialize())
            #expect(try Self.work(probe: true).kind == "linux-probe")
        }

        @Test func `the record says its scope and the repositories it tested, and a narrow sweep keeps every head it read`() throws {
            #expect(String(JSON(record: try Self.work())["scope"]) == "whole")
            #expect(String(JSON(record: try Self.work(probe: true))["scope"]) == "probe")
            var work = try Self.work()
            work.narrow = true
            let record = JSON(record: work)
            #expect(String(record["scope"]) == "narrow")
            #expect(record["tested"].array?.map { String($0) } == ["stack/alpha", "stack/beta", "stack/gamma"])
            let held = try JSON.parse(#"{"heads": {"old": "1"}, "green": {}}"#)
            let state = JSON(state: held, after: work, record: "f")
            #expect(state["heads"].object?.map(\.key) == ["alpha", "beta", "gamma"])
            #expect(String(state["started"]) == "2026-01-02T03:00:00Z")
        }

        @Test func `a result without an owner, or that no tested repository takes, is lost`() throws {
            var work = try Self.work()
            work.results.append(try JSON.parse(#"{"owner": "other", "name": "alpha", "state": "green", "detail": "", "part": "linux-1"}"#))
            work.results.append(try JSON.parse(#"{"name": "gamma", "state": "green", "detail": "", "part": "linux-2"}"#))
            #expect(work.lost.map { "\(String($0["owner"]))/\(String($0["name"]))" } == ["/gamma", "other/alpha"])
            #expect(try Self.work().lost.isEmpty)
        }
    }
#endif
