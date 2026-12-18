#if Store && Rules
    import Cardinal
    public import Census
    import Census_SQL
    import Census_Store
    import Git
    public import ISO_9075_Call_Level_Interface
    import SQL
    import Tagged
    import Time

    extension Census.Laws {
        public struct Kept: Equatable, Sendable {
            public var results: [Swift.String]
            public var jobs: [Swift.Int]
            public var totals: [Swift.Int]
        }

        public static func retaining<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            let store = Census.Store(database)
            do {
                try await store.install()
            } catch {
                return [.init(law: "the schema installs", expected: "no error", actual: "\(error)")]
            }
            let head = Git.Object.ID.invented(401)
            let r = (0...5).map { Census.Repository.ID("retaining/r\($0)") }
            let start: Int64 = 30_000 * 86_400
            func sweep(_ kind: Census.Check.Kind = .linux, at seconds: Int64, _ checked: [(Census.Repository.ID, Cardinal?)]) -> Census.Sweep {
                let at = Time.Instant(secondsSinceUnixEpoch: seconds)
                let run = "https://invented.example/retaining/\(kind.rawValue)/\(seconds)"
                return .init(
                    kind: kind,
                    run: run,
                    at: at,
                    jobs: [.init(name: "sweep / Part (one)", part: "one", tested: 1, build: 1, test: 1)],
                    results: checked.map { repository, seconds in
                        .init(repository: repository, head: head, kind: kind, state: .green, detail: "", testSeconds: seconds, run: run, at: at)
                    },
                    lint: [.init(repository: r[0], head: head, tool: .swiftLinter, measured: true, findings: 1, run: run, at: at)],
                    rules: [.init(repository: r[0], head: head, tool: .swiftLinter, rule: "forwarder", severity: .warning, findings: 1, run: run, at: at)]
                )
            }
            let day = 86_400 as Int64
            let history: [Census.Sweep] = [
                sweep(at: start, [(r[0], 1), (r[1], 1), (r[2], 1), (r[3], 1)]),
                sweep(at: start + day, [(r[0], 2), (r[1], 2)]),
                sweep(at: start + 2 * day, [(r[0], 3), (r[2], 3)]),
                sweep(at: start + 3 * day, [(r[1], 4)]),
                sweep(at: start + 4 * day + 100, [(r[0], 7), (r[4], nil)]),
                sweep(at: start + 4 * day + 200, [(r[0], 5), (r[5], 5)]),
                sweep(at: start + 4 * day + 300, [(r[0], 1), (r[1], 6)]),
                sweep(at: start + 4 * day + 400, [(r[0], 3)]),
                sweep(at: start + 4 * day + 500, [(r[0], nil)]),
                sweep(.macos, at: start + day, [(r[0], 1), (r[3], 1)]),
                sweep(.macos, at: start + 2 * day, [(r[1], 1)]),
                sweep(.macos, at: start + 5 * day, [(r[0], 1)]),
                sweep(.validate, at: start, [(r[0], nil)]),
                sweep(.validate, at: start + day, [(r[0], nil)]),
            ]
            for each in history { _ = try await store.record(each) }

            expect(
                "a day of an even count of test times has the lower of the two middle ones as its median",
                try await store.days(repository: r[0]).first { $0.day.underlying == 30_004 }.map { "\($0.sweeps) \($0.median.map { "\($0)" } ?? "none")" },
                "5 3"
            )

            for newest in [3, 2, 1] {
                let (expected, actual) = try await database.write { connection throws(ISO.`9075`.Error) -> (Kept, Kept) in
                    let expected = Self.retained(
                        newest: newest,
                        sweeps: try Census.Sweep.Record.all.fetch.all(connection),
                        results: try Census.Result.Record.all.fetch.all(connection),
                        jobs: try Census.Sweep.Job.Record.all.fetch.all(connection).map(\.sweep),
                        totals: try Census.Lint.Total.Record.all.fetch.all(connection).map(\.sweep)
                    )
                    try Census.Query.Retaining(newest: Cardinal(UInt(newest))).run(connection)
                    let actual = Kept(
                        results: try Census.Result.Record.keys
                            .fetch.all(connection).map { "\($0.0) \($0.1)" },
                        jobs: try Census.Sweep.Job.Record.sweeps.fetch.all(connection),
                        totals: try Census.Lint.Total.Record.sweeps.fetch.all(connection)
                    )
                    return (expected, actual)
                }
                expect("the results, jobs and totals kept of the newest \(newest) are those the loop kept", actual, expected)
            }
            return violations
        }

        static func retained(
            newest: Swift.Int,
            sweeps: [Census.Sweep.Record],
            results: [Census.Result.Record],
            jobs: [Swift.Int],
            totals: [Swift.Int]
        ) -> Kept {
            let platform = Swift.Set(Census.Check.Kind.allCases.filter(\.isPlatform).map(\.rawValue))
            let byID = Swift.Dictionary(uniqueKeysWithValues: sweeps.map { ($0.id, $0) })
            var kept: Swift.Set<Swift.Int> = []
            var removed: Swift.Set<Swift.String> = []
            for kind in platform {
                let own = sweeps.filter { $0.kind == kind }.sorted { ($0.at.seconds, $0.id) > ($1.at.seconds, $1.id) }
                guard let latest = own.first else { continue }
                let start = Swift.Int64(Census.Result.Day.day(latest.at.seconds).underlying) * 86_400
                let held = Swift.Set(own.prefix(newest).map(\.id) + own.filter { $0.at.seconds >= start && $0.at.seconds < start + 86_400 }.map(\.id))
                kept.formUnion(held)
                var seen = Swift.Set(results.filter { held.contains($0.sweep) }.map(\.repository))
                let outside =
                    results
                    .filter { byID[$0.sweep]?.kind == kind && !held.contains($0.sweep) }
                    .sorted { a, b in
                        let x = byID[a.sweep].map { ($0.at.seconds, $0.id) } ?? (0, 0)
                        let y = byID[b.sweep].map { ($0.at.seconds, $0.id) } ?? (0, 0)
                        return x != y ? x > y : a.repository < b.repository
                    }
                for row in outside where !seen.insert(row.repository).inserted { removed.insert("\(row.sweep) \(row.repository)") }
            }
            return Kept(
                results: results.sorted { ($0.sweep, $0.repository) < ($1.sweep, $1.repository) }
                    .map { "\($0.sweep) \($0.repository)" }.filter { !removed.contains($0) },
                jobs: jobs.filter(kept.contains).sorted(),
                totals: totals.filter(kept.contains).sorted()
            )
        }
    }
#endif
