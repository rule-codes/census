#if Store && Rules
    public import Census
    import Census_Store
    public import ISO_9075_Call_Level_Interface
    import Tagged
    import Time

    extension Census.Laws {
        public static func plans<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: Swift.String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            func at(_ seconds: Swift.Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            let store = Census.Store(database)
            func failure<Failure: Swift.Error>(installing install: () async throws(Failure) -> Void) async -> Failure? {
                do throws(Failure) {
                    try await install()
                    return nil
                } catch {
                    return error
                }
            }
            if let error = await failure(installing: store.install) {
                return [.init(law: "the schema installs", expected: "no error", actual: "\(error)")]
            }
            let alpha: Census.Repository.ID = "rule-codes/alpha"
            let beta: Census.Repository.ID = "rule-codes/beta"
            let gamma: Census.Repository.ID = "rule-codes/gamma"
            let first = Census.Sweep.Plan(
                kind: .linux,
                run: "https://invented.example/runs/10000",
                started: at(10_000),
                parts: [.init(id: "linux-1", repositories: [beta, alpha]), .init(id: "linux-2", repositories: [gamma])]
            )
            expect("an empty store plans no sweep", try await store.plans(since: at(0)), [])
            try await store.record(first)
            expect("a plan is read back as it was recorded", try await store.plans(since: at(0)), [first])
            expect("a plan that started before the time asked is not read", try await store.plans(since: at(10_000)), [])

            let again = Census.Sweep.Plan(
                kind: .linux,
                run: first.run,
                started: first.started,
                parts: [.init(id: "linux-1", repositories: [alpha])]
            )
            try await store.record(again)
            expect("a plan of the same run replaces the one before", try await store.plans(since: at(0)), [again])

            let later = Census.Sweep.Plan(
                kind: .macos,
                run: "https://invented.example/runs/11000",
                started: at(11_000),
                parts: [.init(id: "macos-1", repositories: [gamma])]
            )
            try await store.record(later)
            expect("the plans are read newest first", try await store.plans(since: at(0)), [later, again])

            _ = try await store.record(
                Census.Sweep(kind: .linux, run: first.run, started: first.started, at: at(12_000), results: [], lint: [])
            )
            expect("a plan whose run has a sweep's record is not read", try await store.plans(since: at(0)), [later])
            return violations
        }
    }
#endif
