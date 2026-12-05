#if Store && Rules
    import Cardinal
    public import Census
    import Git
    import Census_Rules
    import Census_Store
    public import ISO_9075_Call_Level_Interface
    import Tagged
    import Time

    extension Census {
        /// What a census store and its rules must do on any engine, checked over the invented fleets.
        public enum Laws {}
    }

    extension Census.Laws {
        /// Every law `database` breaks; none when it keeps them all. The database must be empty: the laws install the
        /// schema and ingest into it.
        public static func violations<Database: ISO.`9075`.Database>(
            of database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            func count(_ reading: Census.Run.Reading) -> Cardinal { Cardinal(UInt(reading.revisions.count)) }
            let store = Census.Store(database)
            let rules = Census.Rules(database)
            func failure<Failure: Swift.Error>(installingTwice install: () async throws(Failure) -> Void) async -> Failure? {
                do throws(Failure) {
                    try await install()
                    try await install()
                    return nil
                } catch {
                    return error
                }
            }
            if let error = await failure(installingTwice: store.install) {
                return [.init(law: "the schema installs, twice as once", expected: "no error", actual: "\(error)")]
            }
            expect("an empty store has no findings", try await rules.findings(), [])

            let sound = Census.Run.Reading.sound
            let first = try await store.ingest(sound)
            expect("a first ingest stores every revision", first, .init(run: 1, stored: count(sound), known: 0))
            let tally = try await store.tally()
            expect("an ingest stores every fact it read", tally, Census.Tally(sound))
            expect("a sound fleet has no findings", try await rules.findings(), [])

            let second = try await store.ingest(sound)
            expect("a revision already stored only joins the run", second, .init(run: 2, stored: 0, known: count(sound)))
            expect("an ingest of stored revisions writes no fact", try await store.tally(), tally)

            do throws(ISO.`9075`.Failure<Refusal>) {
                try await database.write { connection throws(Refusal) in
                    do throws(ISO.`9075`.Error) {
                        _ = try Census.Store<Database>.ingest(.unsound, on: connection)
                    } catch {
                        throw Refusal()
                    }
                    throw Refusal()
                }
                violations.append(.init(law: "a write that throws after an ingest fails", expected: "the error", actual: "a commit"))
            } catch {}
            expect("a write that throws after an ingest keeps no run", try await store.runs().count, 2)
            expect("a write that throws after an ingest keeps no fact", try await store.tally(), tally)

            let unsound = Census.Run.Reading.unsound
            let third = try await store.ingest(unsound)
            expect("a new commit is a new revision", third, .init(run: 3, stored: count(unsound), known: 0))
            expect("each rule finds what breaks it, in the latest run", try await rules.findings(), Census.Run.Reading.Unsound.findings)
            for rule in Census.Rule.allCases {
                expect(
                    "a rule finds only its own findings: \(rule.rawValue)",
                    try await rules.findings(of: [rule]),
                    Census.Run.Reading.Unsound.findings.filter { $0.rule == rule }
                )
            }
            expect("an earlier run keeps its answer", try await rules.findings(in: second.run), [])

            var dirty = sound
            dirty.revisions = sound.revisions.prefix(1).map {
                .init(
                    revision: .init(repository: $0.revision.repository, commit: $0.revision.commit, dirty: true),
                    packages: $0.packages
                )
            }
            let fourth = try await store.ingest(dirty)
            let fifth = try await store.ingest(dirty)
            expect("a dirty revision is stored each time it is read", [fourth.stored, fifth.stored], [1, 1])
            expect(
                "the runs are kept in the order they were ingested",
                try await store.runs().map(\.name),
                ["sound", "sound", "unsound", "sound", "sound"]
            )

            violations += try await sweeps(of: store)
            let checks = try await store.checks()
            let lint = try await store.lint()

            let held = try await store.tally()
            try await store.prune(keeping: 4, holding: 1_000)
            expect("pruning removes the earlier runs", try await store.runs().map(\.id.underlying), [2, 3, 4, 5])
            expect("pruning keeps every revision a kept run holds", try await store.tally(), held)
            try await store.prune(keeping: 4, holding: 2)
            expect("pruning keeps no runs that hold more revisions than it is told", try await store.runs().map(\.id.underlying), [4, 5])
            try await store.prune(keeping: 1, holding: 0)
            expect("pruning keeps the latest run, whatever it holds", try await store.runs().map(\.id.underlying), [5])
            expect("pruning removes every revision no kept run holds, with its facts", try await store.tally(), Census.Tally(dirty))
            expect("pruning keeps every check", try await store.checks(), checks)
            expect("pruning keeps every lint count", try await store.lint(), lint)
            violations += try await parts(of: store)
            violations += try await history(of: store)
            return violations
        }

        /// Every law of a reading sent in parts that `store` breaks: the parts are one run, which holds what the whole
        /// reading holds and carries the rest of the run before it; parts sent again store nothing and add no run; a
        /// run made from one repository carries every other, but one the fleet no longer holds; and pruning after it
        /// keeps what the kept run holds.
        static func parts<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            func names(_ repositories: [Census.Repository.ID]) -> Set<String> { Set(repositories.map { $0.underlying.lowercased() }) }
            let before = try await store.runs()
            let earlier = names(try await store.repositories())
            let unsound = Census.Run.Reading.unsound
            let read = names(unsound.revisions.map(\.revision.repository.id))
            let parts = stride(from: 0, to: unsound.revisions.count, by: 2).map {
                Census.Run.Reading(name: unsound.name, at: unsound.at, revisions: Array(unsound.revisions[$0..<min($0 + 2, unsound.revisions.count)]))
            }
            var stored = 0
            for part in parts { stored += Int(clamping: try await store.ingest(part, joining: true).stored) }
            let runs = try await store.runs()
            expect("the parts of one reading are one run", runs.count, before.count + 1)
            expect("the parts store each revision of the reading once", stored, unsound.revisions.count)
            let held = names(try await store.repositories())
            expect("the run of the parts holds the reading and carries the rest", held, read.union(earlier))
            let tally = try await store.tally()
            stored = 0
            for part in parts { stored += Int(clamping: try await store.ingest(part, joining: true).stored) }
            expect("parts sent again store nothing", stored, 0)
            expect("parts sent again add no run", try await store.runs(), runs)
            expect("parts sent again write no fact", try await store.tally(), tally)
            expect("parts sent again leave the run as it was", names(try await store.repositories()), held)

            guard let first = unsound.revisions.first else { return violations }
            let one = Census.Run.Reading(name: "one", at: unsound.at, revisions: [first])
            let carried = try await store.ingest(one, joining: true)
            expect("a reading of another name is a run of its own", try await store.runs().count, runs.count + 1)
            expect("a run of one repository stores nothing known", carried.stored, 0)
            expect("a run of one repository carries every other", names(try await store.repositories(in: carried.run)), held)
            let gone = held.subtracting([first.revision.repository.id.underlying.lowercased()]).sorted().first ?? ""
            let fleet = Set(held.subtracting([gone]).map { Census.Repository.ID($0) })
            let within = try await store.ingest(one, carrying: nil, within: fleet)
            expect("a run carries no repository the fleet no longer holds", names(try await store.repositories(in: within.run)), held.subtracting([gone]))
            expect("a run counts what it carries as known", within.known, Cardinal(UInt(held.count - 1)))
            try await store.prune(keeping: 1, holding: 0)
            expect("pruning keeps only the latest run", try await store.runs().map(\.id), [within.run])
            expect("pruning keeps what the latest run holds", names(try await store.repositories()), held.subtracting([gone]))
            return violations
        }

        /// Every law of recording sweeps that `store` breaks: a sweep recorded twice is recorded once, a later sweep
        /// replaces what an earlier one wrote of the same repository, head and kind, an earlier one does not, a check
        /// that is no verdict never replaces one that is, a state keeps the time it began, and the latest check is the
        /// one filtered by state.
        static func sweeps<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            func at(_ seconds: Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            let alpha: Census.Repository.ID = "rule-codes/alpha"
            let beta: Census.Repository.ID = "rule-codes/beta"
            let gamma: Census.Repository.ID = "rule-codes/gamma"
            let first = Git.Object.ID.invented(101)
            let second = Git.Object.ID.invented(102)
            expect("an empty store has no checks", try await store.checks(), [])

            let monday = Census.Sweep.invented(
                at: 1_000,
                checks: [(alpha, first, .green), (beta, first, .red)],
                lint: [(alpha, first, .swiftLinter, 3), (alpha, first, .swiftFormat, 0)]
            )
            expect("a sweep writes each of its rows", try await store.record(monday), .init(checks: 2, lint: 2, results: 2))
            let once = try await store.checks()
            let counted = try await store.lint()
            expect("a sweep's checks are the latest", once, monday.checks)
            expect("a sweep's lint counts are the latest", counted, monday.lint)
            expect("a sweep recorded twice keeps no result again", try await store.record(monday).results, 0)
            expect("a sweep recorded twice is recorded once", try await store.checks(), once)
            expect("a sweep's lint recorded twice is recorded once", try await store.lint(), counted)

            let later = Census.Sweep.invented(at: 1_500, checks: [(alpha, first, .green)])
            _ = try await store.record(later)
            expect("a state that stays keeps the time it began", try await store.checks(repository: alpha).map(\.since), [at(1_000)])
            expect("a state that stays takes the later sweep's time", try await store.checks(repository: alpha).map(\.at), [at(1_500)])

            let tuesday = Census.Sweep.invented(at: 2_000, checks: [(alpha, first, .red)], lint: [(alpha, first, .swiftLinter, 1)])
            _ = try await store.record(tuesday)
            expect("a later sweep replaces a check of the same head", try await store.checks(repository: alpha), tuesday.checks)
            expect("a state that changes begins at the sweep that found it", try await store.checks(repository: alpha).map(\.since), [at(2_000)])
            expect(
                "a later sweep replaces a lint count of the same head",
                try await store.lint(repository: alpha, tool: .swiftLinter),
                tuesday.lint
            )

            let sunday = Census.Sweep.invented(at: 500, checks: [(alpha, first, .green)], lint: [(alpha, first, .swiftLinter, 9)])
            expect("an earlier sweep writes no check or count, and keeps its results", try await store.record(sunday), .init(checks: 0, lint: 0, results: 1))
            expect("an earlier sweep keeps a later check", try await store.checks(repository: alpha), tuesday.checks)
            expect("an earlier sweep keeps a later lint count", try await store.lint(repository: alpha, tool: .swiftLinter), tuesday.lint)

            let unrun = Census.Sweep.invented(at: 2_200, checks: [(alpha, first, .notrun), (beta, first, .notbuilt), (gamma, first, .notrun)])
            expect("a check that is no verdict replaces none, and is kept where there is none", try await store.record(unrun), .init(checks: 1, lint: 0, results: 3))
            expect("a check that is no verdict keeps the verdict", try await store.checks(repository: alpha), tuesday.checks)
            expect("a check that is no verdict is kept where there was none", try await store.checks(repository: gamma).map(\.state), [.notrun])
            let ran = Census.Sweep.invented(at: 2_100, checks: [(gamma, first, .green)])
            expect("a verdict replaces a check that is none, even an earlier sweep's", try await store.record(ran), .init(checks: 1, lint: 0, results: 1))
            expect("a verdict replaces a check that is none", try await store.checks(repository: gamma), ran.checks)
            _ = try await store.record(.invented(at: 2_300, checks: [(gamma, first, .notbuilt)]))
            expect("a verdict outlasts a later check that is none", try await store.checks(repository: gamma), ran.checks)

            expect("a state asks the latest check: alpha is red", try await store.checks(state: .red).map(\.repository), [alpha, beta])
            let wednesday = Census.Sweep.invented(at: 3_000, checks: [(alpha, second, .green)])
            _ = try await store.record(wednesday)
            expect("a state asks the latest check: alpha is green again", try await store.checks(state: .red).map(\.repository), [beta])
            expect("the latest check of a repository is of its latest sweep", try await store.checks(repository: "Rule-Codes/Alpha"), wednesday.checks)
            let shouting = Census.Sweep.invented(at: 3_100, checks: [("Rule-Codes/ALPHA", second, .red)])
            _ = try await store.record(shouting)
            expect(
                "a repository is one whatever its case",
                try await store.checks(repository: alpha).map { "\($0.repository.underlying) \($0.state.description)" },
                ["rule-codes/alpha red"]
            )
            let macos = Census.Sweep.invented(.macos, at: 2_500, checks: [(alpha, first, .red)])
            _ = try await store.record(macos)
            expect(
                "each kind has its latest check, ordered by repository and then by kind",
                try await store.checks().map { "\($0.repository.underlying) \($0.kind.description)" },
                ["rule-codes/alpha linux", "rule-codes/alpha macos", "rule-codes/beta linux", "rule-codes/gamma linux"]
            )
            expect("a kind asks its own checks", try await store.checks(kind: .macos), macos.checks)
            return violations
        }
    }
#endif
