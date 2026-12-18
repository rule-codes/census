#if Inventory
    import Cardinal
    import Census
    import Census_Inventory
    import Git
    import GitHub
    import Tagged
    import Testing
    import Time

    @Suite(.timeLimit(.minutes(1))) struct `Census.Sweep Tests` {
        static let record = #"""
            {
              "platform": "linux",
              "run": "https://invented.example/runs/7",
              "started": "2026-01-02T03:00:00Z",
              "finished": "2026-01-02T04:05:06Z",
              "partial": false,
              "results": [
                {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": "its tests pass", "tests": 2},
                {"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "red", "detail": "its tests fail"},
                {"owner": "stack", "name": "gamma", "sha": "000000000000000000000000000000000000000c", "state": "excepted", "detail": "not on linux", "tests": null},
                {"owner": "stack", "name": "delta", "sha": "000000000000000000000000000000000000000d", "state": "notrun", "detail": "not reached"},
                {"owner": "stack", "name": "zeta", "sha": "0000000000000000000000000000000000000010", "state": "notbuilt", "detail": "not built"},
                {"owner": "stack", "name": "eta", "sha": "0000000000000000000000000000000000000011", "state": "amber", "detail": "unknown"},
                {"owner": "stack", "name": "epsilon", "sha": "", "state": "red", "detail": "no clone"},
                {"name": "", "sha": "000000000000000000000000000000000000000f", "state": "green", "detail": "no name"}
              ],
              "lint": {
                "results": [
                  {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "measured": true,
                   "findings": {"swift-format": 2, "swift-linter": 5, "swiftlint": 0}},
                  {"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "measured": false,
                   "findings": {"swift-format": 0, "swift-linter": 0, "swiftlint": 0}}
                ]
              }
            }
            """#

        static func parsed(_ text: String) throws(Census.Inventory.Error) -> Census.Sweep {
            try Census.Sweep(parsing: Array(text.utf8), organization: "stack")
        }

        @Test func `a record holds its checks and its measured lint counts`() throws {
            let sweep = try Self.parsed(Self.record)
            let at = Time.Instant(secondsSinceUnixEpoch: 1_767_326_706)
            #expect(sweep.kind == .linux)
            #expect(sweep.run == "https://invented.example/runs/7")
            #expect(sweep.at == at)
            #expect(sweep.checks.map(\.repository) == ["stack/alpha", "stack/beta", "stack/gamma", "stack/delta", "stack/zeta"])
            #expect(sweep.checks.map(\.state) == [.green, .red, .excepted, .notrun, .notbuilt])
            #expect(sweep.checks.allSatisfy { $0.since == at })
            #expect(sweep.checks.first?.detail == "its tests pass")
            #expect(sweep.checks.allSatisfy { $0.kind == .linux && $0.at == at && $0.run == sweep.run })
            let measured = sweep.lint.filter(\.measured)
            #expect(measured.map(\.repository) == ["stack/alpha", "stack/alpha", "stack/alpha"])
            #expect(measured.map(\.tool) == [.swiftLinter, .swiftFormat, .swiftlint])
            #expect(measured.map(\.findings) == [5, 2, 0])
            #expect(measured.first?.head == Git.Object.ID(rawValue: "000000000000000000000000000000000000000a"))
            #expect(sweep.lint.filter { !$0.measured }.map(\.repository) == ["stack/beta", "stack/beta", "stack/beta"])
            #expect(sweep.results.map(\.reason) == [nil, .compile, nil, .time, .dependency])
            #expect(sweep.jobs.isEmpty)
        }

        @Test func `a result of another owner names it by its owner or as owner and name`() throws {
            let record = #"""
                {
                  "platform": "linux",
                  "run": "https://invented.example/runs/8",
                  "finished": "2026-01-02T04:05:06Z",
                  "results": [
                    {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green"},
                    {"name": "amazon-s3", "owner": "rule-interfaces", "sha": "000000000000000000000000000000000000000b", "state": "green"},
                    {"owner": "stack", "name": "rule-works/delivery", "sha": "000000000000000000000000000000000000000c", "state": "red"}
                  ]
                }
                """#
            let sweep = try Self.parsed(record)
            #expect(sweep.checks.map(\.repository) == ["stack/alpha", "rule-interfaces/amazon-s3", "rule-works/delivery"])
        }

        @Test func `a result with no owner is refused, and one under an earlier name is stored under the current one`() throws {
            let record = #"""
                {
                  "platform": "linux",
                  "run": "https://invented.example/runs/9",
                  "finished": "2026-01-02T04:05:06Z",
                  "results": [
                    {"name": "github", "sha": "000000000000000000000000000000000000000a", "state": "green"},
                    {"name": "github", "owner": "rule-interfaces", "sha": "000000000000000000000000000000000000000a", "state": "green"},
                    {"name": "old", "owner": "stack", "sha": "000000000000000000000000000000000000000b", "state": "green"}
                  ]
                }
                """#
            let sweep = try Census.Sweep(parsing: Array(record.utf8), organization: "stack", renamed: ["stack/old": "stack/new"])
            #expect(sweep.checks.map(\.repository) == ["rule-interfaces/github", "stack/new"])
        }

        static let recordWithHistory = #"""
            {
              "platform": "macos",
              "run": "https://invented.example/runs/10",
              "started": "2026-01-02T03:00:00Z",
              "finished": "2026-01-02T04:05:06Z",
              "partial": true,
              "rule": "abc",
              "swift": "Apple Swift version 6.4",
              "image": "Xcode 27.2",
              "jobs": [
                {"owner": "stack", "name": "sweep / rule", "part": null, "queued": "2026-01-02T03:00:00Z", "started": "2026-01-02T03:00:10Z",
                 "completed": "2026-01-02T03:05:00Z", "conclusion": "success"},
                {"owner": "stack", "name": "sweep / Part (macos-1)", "part": "macos-1", "queued": "2026-01-02T03:05:00Z",
                 "started": "2026-01-02T03:35:00Z", "completed": "2026-01-02T04:00:00Z", "conclusion": "success"}
              ],
              "parts": [
                {"id": "macos-1", "tested": 2, "members": 3, "files": 40, "build_seconds": 600, "rounds": 1, "test_seconds": 900},
                {"id": "macos-2", "tested": 1, "members": 1, "files": 5}
              ],
              "results": [
                {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "red",
                 "detail": "a test fails: its tests did not end within 1800 s", "tests": 0, "test_seconds": 1800},
                {"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "red", "reason": "crash",
                 "detail": "something", "tests": 4, "test_seconds": 12},
                {"owner": "stack", "name": "gamma", "sha": "000000000000000000000000000000000000000c", "state": "green", "detail": "its tests pass",
                 "tests": 9, "test_seconds": null}
              ],
              "lint": {
                "results": [
                  {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "measured": false,
                   "findings": {"swift-format": 7, "swiftlint": 1}, "notes": {"swift-format": 0, "swiftlint": 2},
                   "unmeasured_tools": ["swift-linter"],
                   "rules": [{"tool": "swift-format", "rule": "format", "severity": "error", "findings": 7},
                             {"tool": "swiftlint", "rule": "explicit_init", "severity": "warning", "findings": 1},
                             {"tool": "swiftlint", "rule": "todo", "severity": "note", "findings": 2},
                             {"tool": "swiftlint", "rule": "force_cast", "severity": "suppressed", "findings": 3}]}
                ]
              }
            }
            """#

        @Test func `a record holds its toolchain, jobs, reasons, test seconds and lint by rule, silenced findings apart`() throws {
            let sweep = try Self.parsed(Self.recordWithHistory)
            #expect(sweep.kind == .macos)
            #expect(sweep.started == Time.Instant(secondsSinceUnixEpoch: 1_767_322_800))
            #expect(sweep.partial)
            #expect(sweep.rule == "abc" && sweep.swift == "Apple Swift version 6.4" && sweep.image == "Xcode 27.2")
            #expect(sweep.jobs.map(\.name) == ["sweep / rule", "sweep / Part (macos-1)", "macos-2"])
            #expect(sweep.jobs.map(\.part) == [nil, "macos-1", "macos-2"])
            #expect(sweep.jobs[1].build == 600 && sweep.jobs[1].test == 900 && sweep.jobs[1].waited == 1_800)
            #expect(sweep.jobs[2].tested == 1 && sweep.jobs[2].queued == nil)
            #expect(sweep.results.map(\.reason) == [.timeout, .crash, nil])
            #expect(sweep.results.map(\.testSeconds) == [1_800, 12, nil])
            #expect(sweep.results.map(\.tests) == [0, 4, 9])
            #expect(
                sweep.lint.map { "\($0.tool) \($0.measured) \($0.findings) \($0.notes)" } == [
                    "swift-linter false 0 0", "swift-format true 7 0", "swiftlint true 1 2",
                ]
            )
            #expect(
                sweep.rules.map { "\($0.tool) \($0.rule) \($0.severity) \($0.findings)" } == [
                    "swift-format format error 7", "swiftlint explicit_init warning 1", "swiftlint todo note 2",
                    "swiftlint force_cast suppressed 3",
                ]
            )
        }

        static let recordWithGates = #"""
            {
              "platform": "linux-release",
              "run": "https://invented.example/runs/12",
              "finished": "2026-01-02T04:05:06Z",
              "results": [
                {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": "its tests pass"}
              ],
              "allocations": [
                {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "red", "detail": "a count did not hold",
                 "lines": [
                   {"target": "Alpha", "call": "Alpha.init()", "count": 0, "expected": 0, "verdict": "held", "written": "generated"},
                   {"target": "Alpha", "call": "Alpha.grow(_:)", "count": 3, "expected": 1, "verdict": "over", "written": "by hand"},
                   {"target": "Alpha", "declaration": "Alpha.map(_:)", "reason": "generic"},
                   {"package": "alpha", "state": "red", "counted": 2, "over": 1, "not counted": 1}
                 ]},
                {"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "excepted", "detail": "no public call", "lines": []}
              ],
              "validate": [
                {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": ""},
                {"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "red", "detail": "README-family-unset"}
              ],
              "readme": [
                {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "red", "detail": "2 findings",
                 "README-GENERATED": 1, "README-PROTOCOL-LAW": "not measured", "README-LAW-BULLET": 1}
              ]
            }
            """#

        @Test func `a record holds the checks of its gates and its allocation counts`() throws {
            let sweep = try Self.parsed(Self.recordWithGates)
            #expect(sweep.kind == .linuxRelease)
            #expect(sweep.results.count == 1)
            #expect(sweep.gates.map(\.kind) == [.allocations, .allocations, .validate, .validate, .readme])
            #expect(sweep.gates.map(\.state) == [.red, .excepted, .green, .red, .red])
            #expect(sweep.gates.last?.detail == "2 findings")
            #expect(sweep.checks.count == 6)
            #expect(sweep.counts.map(\.call) == ["Alpha.init()", "Alpha.grow(_:)"])
            #expect(sweep.counts.map(\.held) == [true, false])
            #expect(sweep.counts.map(\.count) == [0, 3])
            #expect(sweep.counts.allSatisfy { $0.repository == "stack/alpha" && $0.target == "Alpha" })
            #expect(sweep.uncounted.map(\.declaration) == ["Alpha.map(_:)"])
            #expect(sweep.uncounted.map(\.reason) == ["generic"])
        }

        @Test func `a record holds the hop count of each repository`() throws {
            let sweep = try Self.parsed(
                #"""
                {
                  "platform": "macos", "run": "https://invented.example/runs/10", "finished": "2026-01-02T04:05:06Z", "results": [],
                  "hops": [
                    {"owner": "stack", "name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": "3 of 9 functions can change executor",
                     "functions": 9, "switches": 3, "spawns": 1, "unknown": 2, "neither": 3},
                    {"owner": "stack", "name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "notrun", "detail": "not built"}
                  ]
                }
                """#
            )
            #expect(sweep.gates.map(\.kind) == [.hops, .hops])
            #expect(sweep.gates.map(\.state) == [.green, .notrun])
            #expect(sweep.hops.map(\.repository) == ["stack/alpha"])
            #expect(sweep.hops.map(\.switches) == [3])
            #expect(sweep.hops.map(\.neither) == [3])
        }

        @Test func `a reason is read from a result's state and detail`() {
            #expect(Census.Result.Reason(state: .green, detail: "its tests pass") == nil)
            #expect(Census.Result.Reason(state: .red, detail: "a test fails: ✘ Test x failed") == .test)
            #expect(Census.Result.Reason(state: .red, detail: "a test fails: Fatal error: index out of range") == .crash)
            #expect(Census.Result.Reason(state: .red, detail: "its tests did not end within 1800 s") == .timeout)
            #expect(Census.Result.Reason(state: .red, detail: "Sources/A/B.swift:3:1: error: cannot find 'x'") == .compile)
            #expect(Census.Result.Reason(state: .notbuilt, detail: "it depends on beta: x") == .dependency)
            #expect(Census.Result.Reason(state: .notrun, detail: "its checkout could not be fetched at the sweep's head") == .fetch)
            #expect(Census.Result.Reason(state: .notrun, detail: "the part's time ran out before its tests ran alone") == .time)
            #expect(Census.Result.Reason(state: .notrun, detail: "rule codes compose failed: cannot read the manifest") == .tool)
        }

        @Test func `a day is spelled as a date`() {
            #expect(Census.Result.Day.date(0) == "1970-01-01")
            #expect(Census.Result.Day.date(Census.Result.Day.day(1_767_326_706)) == "2026-01-02")
            #expect(Census.Result.Day.day(-1) == -1)
        }

        @Test func `a record without lint has no lint counts`() throws {
            let sweep = try Self.parsed(
                #"{"platform": "linux-release", "run": "https://invented.example/runs/8", "finished": "2026-01-02T04:05:06Z", "results": []}"#
            )
            #expect(sweep.kind == .linuxRelease)
            #expect(sweep.checks.isEmpty)
            #expect(sweep.lint.isEmpty)
        }

        @Test(arguments: [
            #"{"platform": "linux-probe", "run": "https://invented.example/runs/9", "finished": "2026-01-02T04:05:06Z"}"#,
            #"{"platform": "linux", "finished": "2026-01-02T04:05:06Z"}"#,
            #"{"platform": "linux", "run": "https://invented.example/runs/9"}"#,
            #"{"platform": "linux", "run": "https://invented.example/runs/9", "finished": "yesterday"}"#,
            #"["linux"]"#,
            "not json",
        ])
        func `a record of another platform, without a run or without a time is refused`(_ text: String) {
            #expect(throws: Census.Inventory.Error.self) { try Self.parsed(text) }
        }
    }
#endif
