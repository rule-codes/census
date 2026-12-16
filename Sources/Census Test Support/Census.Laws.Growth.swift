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
        public static func growth<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect(_ law: String, _ actual: Int, _ expected: Int) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            func swept(_ kind: Census.Check.Kind) async throws(ISO.`9075`.Error) -> Int {
                try await database.read { connection throws(ISO.`9075`.Error) -> Int in
                    try Census.Result.Swept.of(kind: kind.rawValue).fetch.all(connection).count
                }
            }
            func swept(_ kind: Census.Check.Kind, from: Time.Instant, to: Time.Instant) async throws(ISO.`9075`.Error) -> Int {
                try await database.read { connection throws(ISO.`9075`.Error) -> Int in
                    try Census.Result.Swept.of(kind: kind.rawValue, from: from, to: to).fetch.all(connection).count
                }
            }
            func ids(_ kind: Census.Check.Kind, from: Time.Instant, to: Time.Instant) async throws(ISO.`9075`.Error) -> Int {
                try await database.read { connection throws(ISO.`9075`.Error) -> Int in
                    try Census.Sweep.Record.ids(kind: kind.rawValue, from: from, to: to).fetch.all(connection).count
                }
            }
            func newest(_ kind: Census.Check.Kind, count: Int) async throws(ISO.`9075`.Error) -> Int {
                try await database.read { connection throws(ISO.`9075`.Error) -> Int in
                    try Census.Sweep.Record.newest(kind: kind.rawValue, count: count).fetch.all(connection).count
                }
            }
            func outside(_ kind: Census.Check.Kind, newest count: Int) async throws(ISO.`9075`.Error) -> Int {
                try await database.read { connection throws(ISO.`9075`.Error) -> Int in
                    let kept = try Census.Sweep.Record.newest(kind: kind.rawValue, count: count).fetch.all(connection)
                    return try Census.Result.Swept.of(kind: kind.rawValue, outside: kept).fetch.all(connection).count
                }
            }
            func latest(_ repositories: [String]) async throws(ISO.`9075`.Error) -> Int {
                try await database.read { connection throws(ISO.`9075`.Error) -> Int in
                    try Census.Lint.Record.latest(in: repositories).fetch.all(connection).count
                }
            }
            func at(_ seconds: Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            let store = Census.Store(database)
            let head = Git.Object.ID.invented(301)
            let alpha: Census.Repository.ID = "growth/alpha"
            let beta: Census.Repository.ID = "growth/beta"
            let others: [Census.Repository.ID] = (1...6).map { .init("growth/other-\($0)") }
            let day: Int64 = 20_000 * 86_400

            _ = try await store.record(
                .invented(at: day + 100, checks: [(alpha, head, .green), (beta, head, .red)], lint: [(alpha, head, .swiftLinter, 2)])
            )
            let signalled = try await swept(.linux)
            let summarized = try await swept(.linux, from: at(day), to: at(day + 86_400))
            let linted = try await latest([alpha.underlying])
            let named = try await ids(.linux, from: at(day), to: at(day + 86_400))
            expect("the seeded kind has its results", signalled, 2)
            expect("the seeded repository has its lint", linted, 1)

            for (index, repository) in others.enumerated() {
                let seconds = day + 86_400 * Int64(index + 1)
                _ = try await store.record(
                    .invented(.macos, at: seconds, checks: [(repository, head, .green), (alpha, head, .green)], lint: [(repository, head, .swiftLinter, 1)])
                )
                _ = try await store.record(.invented(.windows, at: seconds + 1, checks: [(repository, head, .red)]))
            }
            expect("a kind's results read no result of another kind", try await swept(.linux), signalled)
            _ = try await store.record(.invented(at: day + 3 * 86_400, checks: [(beta, head, .green)]))
            _ = try await store.record(.invented(at: day - 86_400, checks: [(alpha, head, .green)]))

            expect(
                "a day's results read no result of another day",
                try await swept(.linux, from: at(day), to: at(day + 86_400)),
                summarized
            )
            expect(
                "a day's sweeps read no sweep of another day",
                try await ids(.linux, from: at(day), to: at(day + 86_400)),
                named
            )
            expect("the latest lint of a repository reads no other repository's", try await latest([alpha.underlying]), linted)
            expect(
                "the newest sweeps of a kind are at most as many as asked",
                try await newest(.macos, count: 2),
                2
            )

            for index in 0..<12 {
                _ = try await store.record(.invented(at: day + Int64(10 + index) * 86_400, checks: [(alpha, head, .green)]))
            }
            expect(
                "outside the kept sweeps a kind holds one result per repository it no longer sweeps, however many sweeps there are",
                try await outside(.linux, newest: Swift.Int(clamping: Census.Store<Database>.Kept.sweeps)),
                1
            )
            return violations
        }
    }
#endif
