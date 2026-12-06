#if Store && Rules
    import Cardinal
    import Census
    import Census_Store
    import Git
    import ISO_9075_Call_Level_Interface
    import Tagged
    import Time

    extension Census.Laws {
        /// Every law of a sweep's history that `store` breaks: each result is kept 14 days and each day 90, counted from
        /// the latest sweep; a day sums every result kept of it; a sweep is kept once; its kind's signals are derived
        /// again from the results kept; the counts by rule of a repository and tool are the latest lint's, as a whole;
        /// and a sweep that linted keeps the fleet's totals. The sweeps fall on days 1,000 and later, after every sweep
        /// the other laws record.
        static func history<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            let day: Int64 = 86_400
            let start: Int64 = 1_000 * day
            let iota: Census.Repository.ID = "rule-codes/iota"
            let kappa: Census.Repository.ID = "rule-codes/kappa"
            let head = Git.Object.ID.invented(201)
            func sweep(
                at seconds: Int64,
                _ results: [(Census.Repository.ID, Census.Check.State, Cardinal?)],
                lint: [(Census.Repository.ID, Census.Lint.Tool, Bool, [(String, Census.Lint.Severity, Cardinal)])] = []
            ) -> Census.Sweep {
                let at = Time.Instant(secondsSinceUnixEpoch: seconds)
                let run = "https://invented.example/history/\(seconds)"
                return .init(
                    kind: .linux,
                    run: run,
                    at: at,
                    rule: "rule at \(seconds)",
                    swift: "Swift version 6.4",
                    image: "swift:6.4",
                    jobs: [.init(name: "sweep / Part (linux-1)", part: "linux-1", tested: 2, buildSeconds: 10, testSeconds: 20)],
                    results: results.map { repository, state, seconds in
                        .init(
                            repository: repository, head: head, kind: .linux, state: state,
                            detail: state == .red ? "a test fails: invented" : "invented", tests: 3, testSeconds: seconds,
                            run: run, at: at
                        )
                    },
                    lint: lint.map { repository, tool, measured, rules in
                        .init(
                            repository: repository, head: head, tool: tool, measured: measured,
                            findings: Cardinal(rules.reduce(0) { $0 + UInt(clamping: Int(clamping: $1.2)) }), run: run, at: at
                        )
                    },
                    rules: lint.flatMap { repository, tool, measured, rules in
                        measured
                            ? rules.map { rule, severity, findings in
                                Census.Lint.Count(
                                    repository: repository, head: head, tool: tool, rule: rule, severity: severity, findings: findings,
                                    run: run, at: at
                                )
                            } : []
                    }
                )
            }

            let first = sweep(
                at: start,
                [(iota, .green, 5), (kappa, .green, 1)],
                lint: [(iota, .swiftLinter, true, [("forwarder", .warning, 3), ("compound type name", .warning, 1)])]
            )
            expect("a sweep keeps each of its results", try await store.record(first).results, 2)
            let second = sweep(at: start + 3_600, [(iota, .red, nil), (kappa, .green, 3)])
            _ = try await store.record(second)
            expect(
                "a repository's results are kept newest first, each with its reason",
                try await store.results(repository: iota).map { "\($0.state) \($0.reason?.description ?? "none")" },
                ["red test", "green none"]
            )
            expect(
                "a sweep's record derives the signals of its kind again from the results kept",
                [try await store.signals(repository: iota).map(\.signal.rawValue), try await store.signals(repository: kappa).map(\.signal.rawValue)],
                [["red", "now and then"], []]
            )
            expect(
                "a day sums every result kept of it",
                try await store.days(repository: kappa),
                [
                    .init(
                        repository: kappa, kind: .linux, day: 1_000, sweeps: 2, green: 2, red: 0, medianTestSeconds: 1,
                        longestTestSeconds: 3
                    )
                ]
            )
            let sweeps = try await store.sweeps(kind: .linux)
            expect("the sweeps are kept newest first", sweeps.prefix(2).map(\.run), [second.run, first.run])
            if let id = sweeps.first(where: { $0.run == first.run })?.id {
                let one = try await store.sweeps(sweep: id)
                expect("one sweep is kept with its jobs", one.first?.jobs.map(\.part), ["linux-1"])
                expect(
                    "a sweep that linted keeps the fleet's totals by rule after it",
                    one.first?.totals.filter { $0.tool == .swiftLinter }.map { "\($0.rule) \($0.findings) \($0.repositories)" },
                    ["forwarder 3 1", "compound type name 1 1"]
                )
            } else {
                violations.append(.init(law: "a sweep recorded is kept", expected: first.run, actual: "none"))
            }

            expect(
                "the counts by rule are the latest lint's",
                try await store.counts(repository: iota).map { "\($0.rule) \($0.findings)" },
                ["forwarder 3", "compound type name 1"]
            )
            let fixed = sweep(at: start + 7_200, [], lint: [(iota, .swiftLinter, true, [("forwarder", .warning, 1)])])
            _ = try await store.record(fixed)
            expect(
                "a later lint replaces every count by rule, and a rule that fell to zero has none",
                try await store.counts(repository: iota).map { "\($0.rule) \($0.findings)" },
                ["forwarder 1"]
            )
            let stale = sweep(at: start + 5_000, [], lint: [(iota, .swiftLinter, true, [("forwarder", .warning, 9)])])
            _ = try await store.record(stale)
            expect(
                "an earlier lint keeps the later counts by rule",
                try await store.counts(repository: iota).map { "\($0.rule) \($0.findings)" },
                ["forwarder 1"]
            )
            let unmeasured = sweep(at: start + 8_000, [], lint: [(iota, .swiftLinter, false, [])])
            _ = try await store.record(unmeasured)
            expect("a tool that did not measure leaves no count by rule", try await store.counts(repository: iota), [])
            expect(
                "a tool that did not measure has no count",
                try await store.lint(repository: iota, tool: .swiftLinter).map { "\($0.measured) \($0.findings)" },
                ["false 0"]
            )

            let later = sweep(at: start + 15 * day, [(iota, .green, 2)])
            _ = try await store.record(later)
            expect(
                "results older than 14 days are removed, and their days stay",
                [try await store.results(repository: iota).map(\.run), try await store.days(repository: iota).map { "\($0.day)" }],
                [[later.run], ["1015", "1000"]]
            )
            expect("signals are of the results kept", try await store.signals(repository: iota).map(\.signal.rawValue), [])
            expect("a sweep recorded again keeps nothing new", try await store.record(first).results, 0)
            let old = sweep(at: start - 30 * day, [(iota, .red, 1)])
            expect("a sweep older than the results kept keeps no result", try await store.record(old).results, 0)
            expect(
                "a sweep older than the results kept changes no day",
                try await store.days(repository: iota).map { "\($0.day)" },
                ["1015", "1000"]
            )

            let much = sweep(at: start + 100 * day, [(iota, .green, 2)])
            _ = try await store.record(much)
            expect("days older than 90 are removed", try await store.days(repository: iota).map { "\($0.day)" }, ["1100", "1015"])
            if let id = try await store.sweeps(kind: .linux).first(where: { $0.run == first.run })?.id {
                expect("jobs older than 90 days are removed, and the sweep stays", try await store.sweeps(sweep: id).first?.jobs, [])
            } else {
                violations.append(.init(law: "a sweep is kept for good", expected: first.run, actual: "none"))
            }
            return violations
        }
    }
#endif
