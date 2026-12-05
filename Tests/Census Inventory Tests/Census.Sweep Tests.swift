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
        /// A small invented record of a Linux sweep: five results the census keeps, three it leaves out (an unknown
        /// state, no head, no name), and lint results of which one was not measured.
        static let record = #"""
            {
              "platform": "linux",
              "run": "https://invented.example/runs/7",
              "started": "2026-01-02T03:00:00Z",
              "finished": "2026-01-02T04:05:06Z",
              "partial": false,
              "results": [
                {"name": "alpha", "sha": "000000000000000000000000000000000000000a", "state": "green", "detail": "its tests pass", "tests": 2},
                {"name": "beta", "sha": "000000000000000000000000000000000000000b", "state": "red", "detail": "its tests fail"},
                {"name": "gamma", "sha": "000000000000000000000000000000000000000c", "state": "excepted", "detail": "not on linux", "tests": null},
                {"name": "delta", "sha": "000000000000000000000000000000000000000d", "state": "notrun", "detail": "not reached"},
                {"name": "zeta", "sha": "0000000000000000000000000000000000000010", "state": "notbuilt", "detail": "not built"},
                {"name": "eta", "sha": "0000000000000000000000000000000000000011", "state": "amber", "detail": "unknown"},
                {"name": "epsilon", "sha": "", "state": "red", "detail": "no clone"},
                {"name": "", "sha": "000000000000000000000000000000000000000f", "state": "green", "detail": "no name"}
              ],
              "lint": {
                "results": [
                  {"name": "alpha", "sha": "000000000000000000000000000000000000000a", "measured": true,
                   "findings": {"swift-format": 2, "swift-linter": 5, "swiftlint": 0}},
                  {"name": "beta", "sha": "000000000000000000000000000000000000000b", "measured": false,
                   "findings": {"swift-format": 0, "swift-linter": 0, "swiftlint": 0}}
                ]
              }
            }
            """#

        static func parsed(_ text: String) throws(Census.Inventory.Error) -> Census.Sweep {
            try Census.Sweep(parsing: Array(text.utf8), organization: "rule-codes")
        }

        @Test func `a record holds its checks and its measured lint counts`() throws {
            let sweep = try Self.parsed(Self.record)
            let at = Time.Instant(secondsSinceUnixEpoch: 1_767_326_706)
            #expect(sweep.kind == .linux)
            #expect(sweep.run == "https://invented.example/runs/7")
            #expect(sweep.at == at)
            #expect(sweep.checks.map(\.repository) == ["rule-codes/alpha", "rule-codes/beta", "rule-codes/gamma", "rule-codes/delta", "rule-codes/zeta"])
            #expect(sweep.checks.map(\.state) == [.green, .red, .excepted, .notrun, .notbuilt])
            #expect(sweep.checks.allSatisfy { $0.since == at })
            #expect(sweep.checks.first?.detail == "its tests pass")
            #expect(sweep.checks.allSatisfy { $0.kind == .linux && $0.at == at && $0.run == sweep.run })
            #expect(sweep.lint.map(\.repository) == ["rule-codes/alpha", "rule-codes/alpha", "rule-codes/alpha"])
            #expect(sweep.lint.map(\.tool) == [.swiftLinter, .swiftFormat, .swiftlint])
            #expect(sweep.lint.map(\.findings) == [5, 2, 0])
            #expect(sweep.lint.first?.head == Git.Object.ID(rawValue: "000000000000000000000000000000000000000a"))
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
