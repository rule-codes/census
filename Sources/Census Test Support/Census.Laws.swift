#if Store && Rules
    import Cardinal
    public import Census
    import Census_Rules
    import Census_Store
    public import ISO_9075_Call_Level_Interface
    import Tagged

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

            let held = try await store.tally()
            try await store.prune(keeping: 4, holding: 1_000)
            expect("pruning removes the earlier runs", try await store.runs().map(\.id.underlying), [2, 3, 4, 5])
            expect("pruning keeps every revision a kept run holds", try await store.tally(), held)
            try await store.prune(keeping: 4, holding: 2)
            expect("pruning keeps no runs that hold more revisions than it is told", try await store.runs().map(\.id.underlying), [4, 5])
            try await store.prune(keeping: 1, holding: 0)
            expect("pruning keeps the latest run, whatever it holds", try await store.runs().map(\.id.underlying), [5])
            expect("pruning removes every revision no kept run holds, with its facts", try await store.tally(), Census.Tally(dirty))
            return violations
        }
    }
#endif
