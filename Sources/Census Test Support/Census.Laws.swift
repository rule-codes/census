#if Store && Rules
    import Cardinal
    public import Census
    import Census_Rules
    import Census_Store
    public import Git
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    public import Package
    import Path
    public import Tagged
    import Text
    import Time

    extension Census {
        public enum Laws {}
    }

    extension Census.Laws {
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

            do {
                try await database.write { connection throws(ISO.`9075`.Error) in
                    _ = try Census.Query.Ingesting(.unsound).run(connection)
                    throw .transaction("refused after an ingest")
                }
                violations.append(.init(law: "a write that throws after an ingest fails", expected: "the error", actual: "a commit"))
            } catch {}
            expect("a write that throws after an ingest keeps no run", try await store.runs().count, 2)
            expect("a write that throws after an ingest keeps no fact", try await store.tally(), tally)

            let unsound = Census.Run.Reading.unsound
            let third = try await store.ingest(unsound)
            expect("a new commit is a new revision", third, .init(run: 3, stored: count(unsound), known: 0))
            let placed = Census.Run.Reading.Unsound.placements
            _ = try await store.place(.init(owners: [Census.Laws.organization], placements: placed, at: unsound.at))
            _ = try await store.derive()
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
            violations += try await allocations(of: store)
            violations += try await hops(of: store)
            violations += try await hidden(of: store)
            violations += try await loosenings(of: store)
            return violations
        }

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
            for part in parts { stored += Int(clamping: try await store.ingest(part, joining: .latest).stored) }
            let runs = try await store.runs()
            expect("the parts of one reading are one run", runs.count, before.count + 1)
            expect("the parts store each revision of the reading once", stored, unsound.revisions.count)
            let held = names(try await store.repositories())
            expect("the run of the parts holds the reading and carries the rest", held, read.union(earlier))
            let tally = try await store.tally()
            stored = 0
            for part in parts { stored += Int(clamping: try await store.ingest(part, joining: .latest).stored) }
            expect("parts sent again store nothing", stored, 0)
            expect("parts sent again add no run", try await store.runs(), runs)
            expect("parts sent again write no fact", try await store.tally(), tally)
            expect("parts sent again leave the run as it was", names(try await store.repositories()), held)

            guard let first = unsound.revisions.first else { return violations }
            let one = Census.Run.Reading(name: "one", at: unsound.at, revisions: [first])
            let carried = try await store.ingest(one, joining: .latest)
            expect("a reading of another name is a run of its own", try await store.runs().count, runs.count + 1)
            expect("a run of one repository stores nothing known", carried.stored, 0)
            expect("a run of one repository carries every other", names(try await store.repositories(in: carried.run)), held)
            let gone = held.subtracting([first.revision.repository.id.underlying.lowercased()]).sorted().first ?? ""
            let fleet = Set(held.subtracting([gone]).map { Census.Repository.ID($0) })
            let within = try await store.ingest(one, carrying: nil, within: fleet)
            expect("a run carries no repository the fleet no longer holds", names(try await store.repositories(in: within.run)), held.subtracting([gone]))
            expect("a run counts what it carries as known", within.known, Cardinal(UInt(held.dropFirst().count)))
            try await store.prune(keeping: 1, holding: 0)
            expect("pruning keeps only the latest run", try await store.runs().map(\.id), [within.run])
            expect("pruning keeps what the latest run holds", names(try await store.repositories()), held.subtracting([gone]))
            return violations
        }

        static func sweeps<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            func at(_ seconds: Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            let alpha: Census.Repository.ID = "stack/alpha"
            let beta: Census.Repository.ID = "stack/beta"
            let gamma: Census.Repository.ID = "stack/gamma"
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
            expect("the latest check of a repository is of its latest sweep", try await store.checks(repository: "Stack/Alpha"), wednesday.checks)
            let shouting = Census.Sweep.invented(at: 3_100, checks: [("Stack/ALPHA", second, .red)])
            _ = try await store.record(shouting)
            expect(
                "a repository is one whatever its case",
                try await store.checks(repository: alpha).map { "\($0.repository.underlying) \($0.state.description)" },
                ["stack/alpha red"]
            )
            let macos = Census.Sweep.invented(.macos, at: 2_500, checks: [(alpha, first, .red)])
            _ = try await store.record(macos)
            expect(
                "each kind has its latest check, ordered by repository and then by kind",
                try await store.checks().map { "\($0.repository.underlying) \($0.kind.description)" },
                ["stack/alpha linux", "stack/alpha macos", "stack/beta linux", "stack/gamma linux"]
            )
            expect("a kind asks its own checks", try await store.checks(kind: .macos), macos.checks)
            return violations
        }
    }

    extension Census.Laws {
        static func history<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            let day: Int64 = 86_400
            let start: Int64 = 1_000 * day
            let iota: Census.Repository.ID = "stack/iota"
            let kappa: Census.Repository.ID = "stack/kappa"
            let head = Git.Object.ID.invented(201)
            func sweep(
                _ kind: Census.Check.Kind = .linux,
                at seconds: Int64,
                _ results: [(Census.Repository.ID, Census.Check.State, Cardinal?)],
                lint: [(Census.Repository.ID, Census.Lint.Tool, Bool, [(String, Census.Lint.Severity, Cardinal)])] = []
            ) -> Census.Sweep {
                let at = Time.Instant(secondsSinceUnixEpoch: seconds)
                let run = "https://invented.example/history/\(seconds)"
                return .init(
                    kind: kind,
                    run: run,
                    at: at,
                    rule: "rule at \(seconds)",
                    swift: "Swift version 6.4",
                    image: "swift:6.4",
                    jobs: [.init(name: "sweep / Part (linux-1)", part: "linux-1", tested: 2, build: 10, test: 20)],
                    results: results.map { repository, state, seconds in
                        .init(
                            repository: repository,
                            head: head,
                            kind: kind,
                            state: state,
                            detail: state == .red ? "a test fails: invented" : "invented",
                            tests: 3,
                            testSeconds: seconds,
                            run: run,
                            at: at
                        )
                    },
                    lint: lint.map { repository, tool, measured, rules in
                        .init(
                            repository: repository,
                            head: head,
                            tool: tool,
                            measured: measured,
                            findings: Cardinal(rules.reduce(0) { $0 + UInt(clamping: Int(clamping: $1.2)) }),
                            run: run,
                            at: at
                        )
                    },
                    rules: lint.flatMap { repository, tool, measured, rules in
                        measured
                            ? rules.map { rule, severity, findings in
                                Census.Lint.Count(
                                    repository: repository,
                                    head: head,
                                    tool: tool,
                                    rule: rule,
                                    severity: severity,
                                    findings: findings,
                                    run: run,
                                    at: at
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
                        repository: kappa,
                        kind: .linux,
                        day: 1_000,
                        sweeps: 2,
                        green: 2,
                        red: 0,
                        median: 1,
                        longest: 3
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
                "results are kept by sweeps, not by days, and the days stay",
                [try await store.results(repository: iota).map(\.run), try await store.days(repository: iota).map { "\($0.day.underlying)" }],
                [[later.run, second.run, first.run], ["1015", "1000"]]
            )
            expect("signals are of the results kept", try await store.signals(repository: iota).map(\.signal.rawValue), ["now and then"])
            expect("a sweep recorded again keeps nothing new", try await store.record(first).results, 0)
            let old = sweep(at: start - 30 * day, [(iota, .red, 1)])
            expect("a sweep within the newest of its kind keeps its results, however old", try await store.record(old).results, 1)
            expect(
                "a sweep before the newest day of its kind changes no day",
                try await store.days(repository: iota).map { "\($0.day.underlying)" },
                ["1015", "1000"]
            )

            let macos = sweep(.macos, at: start + 16 * day, [(iota, .green, 2)])
            _ = try await store.record(macos)
            let daily = (0..<10).map { sweep(at: start + (20 + $0) * day, [(kappa, .green, 1)]) }
            for each in daily { _ = try await store.record(each) }
            expect(
                "a repository checked only in an old sweep keeps its latest result",
                try await store.results(repository: iota, kind: .linux).map(\.run),
                [later.run]
            )
            expect(
                "an 11th sweep of a kind removes the oldest one's other results",
                try await store.results(repository: kappa).map(\.run),
                daily.reversed().map(\.run)
            )
            expect("a sweep of another kind keeps its results", try await store.results(repository: iota, kind: .macos).map(\.run), [macos.run])
            expect("a limit of 1 keeps the newest sweep", try await store.sweeps(limit: 1).count, 1)
            expect(
                "a limit of 1 keeps the newest result of each kind",
                try await store.results(repository: iota, limit: 1).map(\.run),
                [macos.run, later.run]
            )
            let held = try await store.sweeps(kind: .linux, limit: 100)
            if let oldest = held.first(where: { $0.run == first.run })?.id, let newest = held.first(where: { $0.run == daily.last?.run })?.id {
                let one = try await store.sweeps(sweep: oldest).first
                expect("a sweep outside the newest of its kind keeps no jobs and no totals, and the sweep stays", [one?.jobs.count, one?.totals.count], [0, 0])
                expect("a sweep among the newest of its kind keeps its jobs", try await store.sweeps(sweep: newest).first?.jobs.map(\.part), ["linux-1"])
            } else {
                violations.append(.init(law: "a sweep is kept for good", expected: first.run, actual: "none"))
            }

            let busy = (0..<11).map { sweep(at: start + 40 * day + Int64($0) * 3_600, [(kappa, .green, 1)]) }
            for each in busy { _ = try await store.record(each) }
            expect(
                "the sweeps of the newest day of a kind keep their results, so that the day stays whole",
                [try await store.results(repository: kappa).count, try await store.days(repository: kappa).first.map { Int(clamping: $0.sweeps) } ?? 0],
                [11, 11]
            )

            let much = sweep(at: start + 100 * day, [(iota, .green, 2)])
            _ = try await store.record(much)
            expect("days older than 90 are removed", try await store.days(repository: iota).map { "\($0.day.underlying)" }, ["1100", "1016", "1015"])
            expect("a later result replaces the latest kept of an old sweep", try await store.results(repository: iota, kind: .linux).map(\.run), [much.run])
            return violations
        }
    }

    extension Census.Laws {
        static func allocations<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            let lambda: Census.Repository.ID = "stack/lambda"
            let head = Git.Object.ID.invented(301)
            func sweep(at seconds: Int64, state: Census.Check.State, calls: [(String, Cardinal, Cardinal)], uncounted: [(String, String)]) -> Census.Sweep {
                let at = Time.Instant(secondsSinceUnixEpoch: seconds)
                let run = "https://invented.example/allocations/\(seconds)"
                return .init(
                    kind: .linuxRelease,
                    run: run,
                    at: at,
                    results: [],
                    lint: [],
                    gates: [
                        .init(repository: lambda, head: head, kind: .allocations, state: state, detail: "invented", run: run, at: at),
                        .init(repository: lambda, head: head, kind: .validate, state: .green, detail: "", run: run, at: at),
                    ],
                    counts: calls.map { call, count, expected in
                        .init(
                            repository: lambda,
                            head: head,
                            target: "Lambda",
                            call: call,
                            count: count,
                            expected: expected,
                            held: count <= expected,
                            run: run,
                            at: at
                        )
                    },
                    uncounted: uncounted.map { declaration, reason in
                        .init(repository: lambda, head: head, target: "Lambda", declaration: declaration, reason: reason, run: run, at: at)
                    }
                )
            }
            let first = sweep(at: 5_000, state: .red, calls: [("Lambda.b()", 2, 1), ("Lambda.a()", 0, 0)], uncounted: [("Lambda.map(_:)", "generic")])
            _ = try await store.record(first)
            expect(
                "the gates are checks of their own kind",
                try await store.checks(repository: lambda).map { "\($0.kind.description) \($0.state.description)" },
                ["allocations red", "validate green"]
            )
            expect(
                "a sweep's counts are held, by target and call",
                try await store.allocations(repository: lambda).counts.map { "\($0.call) \($0.held)" },
                ["Lambda.a() true", "Lambda.b() false"]
            )
            expect("a sweep's declarations not counted are held", try await store.allocations(repository: lambda).uncounted.map(\.reason), ["generic"])

            let second = sweep(at: 6_000, state: .green, calls: [("Lambda.a()", 0, 0)], uncounted: [])
            _ = try await store.record(second)
            expect("a later sweep's counts replace those held as a whole", try await store.allocations(repository: lambda).counts.map(\.call), ["Lambda.a()"])
            expect("a later sweep's counts leave no declaration it counted", try await store.allocations(repository: lambda).uncounted, [])

            _ = try await store.record(sweep(at: 5_500, state: .red, calls: [("Lambda.c()", 5, 0)], uncounted: []))
            expect("an earlier sweep leaves the counts held", try await store.allocations(repository: lambda).counts.map(\.call), ["Lambda.a()"])

            _ = try await store.record(sweep(at: 7_000, state: .excepted, calls: [], uncounted: []))
            expect("a count with no public call leaves none", try await store.allocations(repository: lambda), Census.Allocations(counts: [], uncounted: []))
            _ = try await store.record(sweep(at: 6_500, state: .red, calls: [("Lambda.d()", 1, 0)], uncounted: []))
            expect("an earlier sweep leaves none after a later check", try await store.allocations(repository: lambda).counts, [])
            return violations
        }
    }
    extension Census.Laws {
        static func hops<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            let mu: Census.Repository.ID = "stack/mu"
            let head = Git.Object.ID.invented(302)
            func sweep(at seconds: Int64, switches: Cardinal) -> Census.Sweep {
                let at = Time.Instant(secondsSinceUnixEpoch: seconds)
                let run = "https://invented.example/hops/\(seconds)"
                return .init(
                    kind: .macos,
                    run: run,
                    at: at,
                    results: [],
                    lint: [],
                    gates: [.init(repository: mu, head: head, kind: .hops, state: .green, detail: "invented", run: run, at: at)],
                    hops: [
                        .init(
                            repository: mu,
                            head: head,
                            functions: 10,
                            switches: switches,
                            spawns: 1,
                            unknown: 0,
                            neither: 5,
                            run: run,
                            at: at
                        )
                    ]
                )
            }
            _ = try await store.record(sweep(at: 5_000, switches: 4))
            expect(
                "the hop count is a check of its own kind",
                try await store.checks(repository: mu).map { "\($0.kind.description) \($0.state.description)" },
                ["hops green"]
            )
            expect("a sweep's hop count is held", try await store.allocations(repository: mu).hops.map(\.switches), [4])
            _ = try await store.record(sweep(at: 6_000, switches: 2))
            expect("a later sweep's hop count replaces the one held", try await store.allocations(repository: mu).hops.map(\.switches), [2])
            _ = try await store.record(sweep(at: 5_500, switches: 7))
            expect("an earlier sweep leaves the hop count held", try await store.allocations(repository: mu).hops.map(\.switches), [2])
            expect(
                "the hop count is no gate of readiness",
                try await store.readiness(of: [mu]).first?.missing.contains { $0.hasPrefix("hops") },
                false
            )
            return violations
        }
    }

    extension Census.Laws {
        static func hidden<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            let nu: Census.Repository.ID = "stack/nu"
            let head = Git.Object.ID.invented(303)
            func sweep(at seconds: Int64, hidden: Cardinal, clean: Cardinal, function: String) -> Census.Sweep {
                let at = Time.Instant(secondsSinceUnixEpoch: seconds)
                let run = "https://invented.example/hidden/\(seconds)"
                return .init(
                    kind: .macos,
                    run: run,
                    at: at,
                    results: [],
                    lint: [],
                    gates: [.init(repository: nu, head: head, kind: .hidden, state: .green, detail: "invented", run: run, at: at)],
                    hidden: [
                        .init(
                            repository: nu,
                            head: head,
                            functions: 10,
                            hidden: hidden,
                            unknown: 1,
                            clean: clean,
                            sources: .init(
                                taskLocal: 0,
                                global: hidden,
                                clock: 1,
                                random: 0,
                                environment: 0,
                                files: 0,
                                network: 0,
                                processes: 0
                            ),
                            run: run,
                            at: at
                        )
                    ],
                    entries: [
                        .init(
                            repository: nu,
                            head: head,
                            function: function,
                            sources: ["global", "clock"],
                            lines: ["Sources/Nu/Nu.swift:4"],
                            run: run,
                            at: at
                        )
                    ]
                )
            }
            _ = try await store.record(sweep(at: 5_000, hidden: 4, clean: 5, function: "Nu.now()"))
            expect(
                "the hidden-dependency count is a check of its own kind",
                try await store.checks(repository: nu).map { "\($0.kind.description) \($0.state.description)" },
                ["hidden green"]
            )
            expect("a sweep's hidden-dependency count is held", try await store.allocations(repository: nu).hidden.map(\.hidden), [4])
            expect(
                "a sweep's entries are held with their kinds and lines",
                try await store.allocations(repository: nu).entries.map { "\($0.function) \($0.sources) \($0.lines)" },
                [#"Nu.now() ["global", "clock"] ["Sources/Nu/Nu.swift:4"]"#]
            )
            _ = try await store.record(sweep(at: 6_000, hidden: 2, clean: 7, function: "Nu.later()"))
            expect("a later sweep's hidden-dependency count replaces the one held", try await store.allocations(repository: nu).hidden.map(\.hidden), [2])
            expect("a later sweep's entries replace the ones held", try await store.allocations(repository: nu).entries.map(\.function), ["Nu.later()"])
            _ = try await store.record(sweep(at: 5_500, hidden: 7, clean: 2, function: "Nu.earlier()"))
            expect("an earlier sweep leaves the hidden-dependency count held", try await store.allocations(repository: nu).hidden.map(\.hidden), [2])
            expect(
                "the hidden-dependency count is no gate of readiness",
                try await store.readiness(of: [nu]).first?.missing.contains { $0.hasPrefix("hidden") },
                false
            )
            return violations
        }
    }

    extension Census.Laws {
        static func loosenings<Database: ISO.`9075`.Database>(
            of store: Census.Store<Database>
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            let xi: Census.Repository.ID = "stack/xi"
            func sweep(at seconds: Int64, _ found: [(commit: UInt, line: Cardinal, named: Bool)]) -> Census.Sweep {
                let at = Time.Instant(secondsSinceUnixEpoch: seconds)
                let run = "https://invented.example/loosenings/\(seconds)"
                return .init(
                    kind: .linux,
                    run: run,
                    at: at,
                    results: [],
                    lint: [],
                    loosenings: found.map {
                        .init(
                            repository: xi,
                            commit: .invented($0.commit),
                            file: "Tests/Xi Tests/Xi Tests.swift",
                            line: $0.line,
                            kind: "expectation",
                            test: "adds",
                            named: $0.named,
                            run: run,
                            at: at
                        )
                    }
                )
            }
            func listed() async throws(ISO.`9075`.Error) -> [String] {
                try await store.loosenings(repository: xi).map { "\($0.commit.description.suffix(3)) \(Int(clamping: $0.line)) \($0.named) \($0.at.seconds)" }
            }
            _ = try await store.record(sweep(at: 7_000, [(0x401, 4, false)]))
            expect("a sweep's loosened expectation is held with its commit and whether it is named", try await listed(), ["401 4 false 7000"])
            _ = try await store.record(sweep(at: 8_000, [(0x401, 4, false), (0x402, 9, true)]))
            expect(
                "a later sweep adds what it found first, newest first, and keeps the first sweep of what it found again",
                try await listed(),
                ["402 9 true 8000", "401 4 false 7000"]
            )
            expect("a list of loosened expectations holds no more than it is told", try await store.loosenings(repository: xi, limit: Cardinal(1 as UInt)).count, 1)
            expect("the loosened expectations of another repository are not listed", try await store.loosenings(repository: "stack/omicron").count, 0)
            return violations
        }
    }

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
            let alpha: Census.Repository.ID = "stack/alpha"
            let beta: Census.Repository.ID = "stack/beta"
            let gamma: Census.Repository.ID = "stack/gamma"
            let first = Census.Sweep.Plan(
                kind: .linux,
                run: "https://invented.example/runs/10000",
                started: at(10_000),
                parts: [.init(id: "linux-1", repositories: [beta, alpha]), .init(id: "linux-2", repositories: [gamma])]
            )
            expect("an empty store plans no sweep", try await Census.Sweep.Plan.running(since: at(0), in: database), [])
            try await Census.Sweep.Plan.record(first, in: database)
            expect("a plan is read back as it was recorded", try await Census.Sweep.Plan.running(since: at(0), in: database), [first])
            expect("a plan that started before the time asked is not read", try await Census.Sweep.Plan.running(since: at(10_000), in: database), [])

            let again = Census.Sweep.Plan(
                kind: .linux,
                run: first.run,
                started: first.started,
                parts: [.init(id: "linux-1", repositories: [alpha])]
            )
            try await Census.Sweep.Plan.record(again, in: database)
            expect("a plan of the same run replaces the one before", try await Census.Sweep.Plan.running(since: at(0), in: database), [again])

            let later = Census.Sweep.Plan(
                kind: .macos,
                run: "https://invented.example/runs/11000",
                started: at(11_000),
                parts: [.init(id: "macos-1", repositories: [gamma])]
            )
            try await Census.Sweep.Plan.record(later, in: database)
            expect("the plans are read newest first", try await Census.Sweep.Plan.running(since: at(0), in: database), [later, again])

            _ = try await store.record(
                Census.Sweep(kind: .linux, run: first.run, started: first.started, at: at(12_000), results: [], lint: [])
            )
            expect("a plan whose run has a sweep's record is not read", try await Census.Sweep.Plan.running(since: at(0), in: database), [later])
            return violations
        }
    }

    extension Census.Laws {
        public static func renames<Database: ISO.`9075`.Database>(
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
            let former = slug("example-org-chart")
            let renamed = slug("chart")
            let other = slug("lock")
            let stated = Census.Repository.Statement(class: .standard, readme: "E", embeddedTarget: "Example Chart")
            func reading(_ name: Swift.String, _ words: Swift.String, commit: Git.Object.ID) -> Census.Run.Reading {
                .init(
                    name: name,
                    at: at(1_795_000_000),
                    revisions: [
                        library(.atom, "lock", products: ["Lock"], targets: ["Lock"], types: ["Lock"]),
                        library(.standard, words, commit: commit, products: ["Chart"], targets: ["Chart"], types: ["Chart"]),
                    ]
                )
            }
            _ = try await store.ingest(reading("before", "example-org-chart", commit: .invented(1)))
            _ = try await store.place(
                .init(
                    owners: [organization],
                    placements: [
                        .init(repository: other, visibility: .public, archived: false, statement: .init(class: .atom)),
                        .init(repository: former, visibility: .public, archived: false, description: "A chart."),
                    ],
                    at: at(1)
                )
            )
            expect("a placed repository is stated", try await store.state([(former, stated)], at: at(2)), .success(1))
            _ = try await store.ingest(reading("after", "chart", commit: .invented(2)))
            let again = Census.Repository.Statement(class: .standard, readme: "E", platforms: ["linux"], embeddedTarget: "Chart")
            expect(
                "a renamed repository is stated under its new name",
                try await store.state([(renamed, again)], renaming: [.init(of: former, to: renamed)], at: at(3)),
                .success(1)
            )
            expect(
                "a renamed repository keeps one row, with where it is held and its description",
                try await store.placements(),
                [
                    .init(
                        repository: renamed,
                        visibility: .public,
                        archived: false,
                        description: "A chart.",
                        statement: .init(
                            class: .standard,
                            readme: "E",
                            platforms: ["linux"],
                            embeddedTarget: "Chart",
                            former: [former.description]
                        )
                    ),
                    .init(repository: other, visibility: .public, archived: false, statement: .init(class: .atom)),
                ]
            )
            let placing = [Census.Placement(repository: renamed, visibility: .public, archived: false)]
            _ = try await store.state([(former, stated)], placing: [.init(repository: former, visibility: .public, archived: false)], at: at(4))
            expect(
                "a repository held under both names is stated under its new name",
                try await store.state([(renamed, again)], placing: placing, renaming: [.init(of: former, to: renamed)], at: at(5)),
                .success(1)
            )
            expect(
                "a repository held under both names keeps the row of its new name",
                try await store.placements().map(\.repository),
                [renamed, other]
            )
            expect("a write that changes a statement leaves the latest run to be derived", try await store.derive() != nil, true)
            expect("a derived run has nothing left to derive", try await store.derive(), nil)
            let held = try await store.placements()
            _ = try await store.place(.init(owners: [organization], placements: held, at: at(6)))
            expect("a listing that states nothing new, listed later, leaves the run derived", try await store.derive(), nil)
            _ = try await store.state([(renamed, again)], at: at(7))
            expect("a statement held already leaves the run derived", try await store.derive(), nil)
            expect("a statement held already changes no row", try await store.placements(), held)
            let described = held.map {
                Census.Placement(repository: $0.repository, visibility: $0.visibility, archived: $0.archived, description: "Moved.", statement: $0.statement)
            }
            _ = try await store.place(.init(owners: [organization], placements: described, at: at(8)))
            expect("a listing that changes a description leaves the run to be derived", try await store.derive() != nil, true)
            return violations
        }
    }

    extension Census.Laws {
        public static let organization: GitHub.Owner.Login = "stack"

        public static func slug(_ words: String) -> GitHub.Repository.Slug {
            .init(owner: organization, name: .init(words))
        }

        public static func package(_ words: String) -> Census.Package.ID {
            .init(slug(words).description)
        }

        public static func identity(_ words: String) -> String { words }

        public static func library(
            _ class: Census.Repository.Class,
            _ words: String,
            commit: Git.Object.ID = .invented(1),
            dependencies: [GitHub.Repository.Slug] = [],
            products: [Package::Package.Product.Name],
            targets: [Package::Package.Target.Name],
            types: [Census.Declaration.Path]
        ) -> Census.Revision.Facts {
            .invented(
                organization: organization,
                name: .init(words),
                commit: commit,
                class: `class`,
                dependencies: dependencies,
                products: products,
                targets: targets,
                types: types
            )
        }
    }

    extension Census.Laws {
        public static func interface<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let repository: Census.Repository.ID = "stack/Box"
            func read(_ head: UInt, at seconds: Swift.Int64, _ symbols: [Census.Interface.Symbol]) -> Census.Interface {
                .init(
                    repository: repository,
                    head: .invented(head),
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: .init(secondsSinceUnixEpoch: seconds),
                    symbols: symbols
                )
            }
            let box = Census.Interface.Symbol(
                module: "Box",
                kind: "struct",
                name: "Box",
                declaration: "struct Box<Value>",
                conformances: ["Swift.Sendable where Value: Sendable", "Swift.Equatable"]
            )
            let map = Census.Interface.Symbol(module: "Box", kind: "method", name: "Box.map(_:)", declaration: "func map<T>(_ transform: (Value) -> T) -> Box<T>")
            let first = read(0xa, at: 1_795_000_000, [box, map])
            let later = read(0xb, at: 1_795_000_100, [map, box])
            let earlier = read(0xc, at: 1_794_000_000, [box])
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> [Census.Interface?] in
                _ = try Census.Query.Interfacing(first).run(connection)
                let held = try Census.Query.Interface(repository: "stack/box").run(connection)
                _ = try Census.Query.Interfacing(later).run(connection)
                _ = try Census.Query.Interfacing(earlier).run(connection)
                return [held, try Census.Query.Interface(repository: repository).run(connection)]
            }
            let asked = Census.Interface(
                repository: "stack/box",
                head: first.head,
                platform: first.platform,
                run: first.run,
                at: first.at,
                symbols: first.symbols
            )
            let expected: [Census.Interface?] = [asked, later]
            let law =
                "a repository's interface is the latest one recorded, its symbols in the order given and its conformances as given; an earlier one recorded after it is not kept, and a repository is found in any case, named as asked"
            return found == expected ? [] : [.init(law: law, expected: "\(expected)", actual: "\(found)")]
        }
    }

    extension Census.Laws {
        public static func namesakes<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var taking = library(.composition, "chart", dependencies: [slug("pair")], products: ["Chart"], targets: ["Chart"], types: ["Chart", "Chart.Pair"])
            taking.requirements.append(.init(package: package("chart"), target: "Chart", kind: .product, name: "Pair", provider: "pair"))
            func fields(_ words: String, _ owner: Census.Declaration.Path, _ results: [String]) -> [Census.Member] {
                results.enumerated().map { index, result in
                    .init(
                        package: package(words),
                        target: .init(words.prefix(1).uppercased() + words.dropFirst()),
                        owner: owner,
                        kind: .let,
                        name: "m\(index)",
                        result: result,
                        isStored: true,
                        file: "Sources/A.swift"
                    )
                }
            }
            var pair = library(.atom, "pair", products: ["Pair"], targets: ["Pair"], types: ["Pair"])
            pair.members += fields("pair", "Pair", ["Int", "String"])
            var eigen = library(.atom, "eigen", products: ["Eigen"], targets: ["Eigen"], types: ["Eigen", "Eigen.Pair", "Eigen.Error"])
            eigen.members += fields("eigen", "Eigen.Pair", ["Int", "String"])
            let books = GitHub.Repository.Slug(owner: "acme", name: "books")
            let reading = Census.Run.Reading(
                name: "namesakes",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [
                    pair,
                    library(.atom, "error", products: ["Error"], targets: ["Error"], types: ["Error"]),
                    eigen,
                    taking,
                    library(.standard, "iso-1", products: ["ISO 1"], targets: ["ISO 1"], types: ["ISO.1", "ISO.1.Pair"]),
                    .invented(organization: books.owner, name: books.name, class: .product, products: ["Books"], targets: ["Books"], types: ["Books", "Books.Shelf.Pair"]),
                ]
            )
            let classes: [(GitHub.Repository.Slug, Census.Repository.Class)] = [
                (slug("pair"), .atom), (slug("error"), .atom), (slug("eigen"), .atom), (slug("chart"), .composition),
                (slug("iso-1"), .standard), (books, .product),
            ]
            let placements = classes.map { repository, stated in
                Census.Placement(repository: repository, visibility: .public, archived: false, statement: .init(class: stated))
            }
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> [Census.Namesake] in
                let ingestion = try Census.Query.Ingesting(reading).run(connection)
                _ = try Census.Query.Placing(
                    .init(owners: [organization, books.owner], placements: placements, at: reading.at)
                )
                .run(connection)
                return try Census.Query.Namesakes(of: ingestion.run).run(connection)
            }
            let expected: [Census.Namesake] = [
                .init(atom: "stack/pair", repository: "acme/books", path: "Books.Shelf.Pair", kind: .struct),
                .init(atom: "stack/pair", repository: "stack/eigen", path: "Eigen.Pair", kind: .struct, sharesShape: true),
            ]
            let law =
                "a namesake is a public nested type named for an atom its package does not take; a support name, a standard's type and a type of a package that takes the atom are none; it shares the atom's shape when a type of the atom has its kind and shape"
            return found == expected ? [] : [.init(law: law, expected: "\(expected)", actual: "\(found)")]
        }
    }

    extension Census.Laws {
        public static func reports<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let repository: Census.Repository.ID = "stack/Box"
            let heads = ["a", "b", "c"].compactMap { Git.Object.ID(rawValue: Swift.String(repeating: $0, count: 40)) }
            guard heads.count == 3 else { return [.init(law: "an invented head is a head", expected: "3 heads", actual: "\(heads.count)")] }
            func head(_ letter: Swift.String) -> Git.Object.ID { heads[["a", "b", "c"].firstIndex(of: letter) ?? 0] }
            func at(_ seconds: Swift.Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            func coverage(_ letter: Swift.String, _ seconds: Swift.Int64, _ state: Census.Check.State) -> Census.Coverage {
                .init(
                    repository: repository,
                    head: head(letter),
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: at(seconds),
                    state: state,
                    lines: .init(total: 10, executed: state == .green ? 10 : 7),
                    passed: true,
                    functions: [
                        .init(target: "Box", name: "Box.map(_:)", file: "Sources/Box/Box.swift", line: 4, count: state == .green ? 2 : 0, state: state == .green ? .executed : .never),
                        .init(target: "Box", name: "Box.metal", state: .absent),
                    ]
                )
            }
            func conformances(_ letter: Swift.String, _ seconds: Swift.Int64) -> Census.Conformances {
                .init(
                    repository: repository,
                    head: head(letter),
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: at(seconds),
                    state: .red,
                    types: 1,
                    answers: [
                        .init(target: "Box", type: "Box", conformance: "Sendable", state: "declared", generic: true, finding: "declared and inferred"),
                        .init(target: "Box", type: "Box", conformance: "Hashable", state: "missing", generic: true, message: "Value is not Hashable"),
                    ]
                )
            }
            func unused(_ letter: Swift.String, _ seconds: Swift.Int64) -> Census.Unused {
                .init(
                    repository: repository,
                    head: head(letter),
                    platform: "linux",
                    run: "https://invented.example/runs/\(seconds)",
                    at: at(seconds),
                    dependents: ["stack/crate", "stack/shelf"],
                    symbols: [
                        .init(module: "Box", name: "Box", kind: "struct", word: "Box", dependents: ["stack/crate"]),
                        .init(module: "Box", name: "Box.flatten()", kind: "method", word: "flatten"),
                    ]
                )
            }
            let first = (coverage("a", 1_795_000_000, .red), conformances("a", 1_795_000_000), unused("a", 1_795_000_000))
            let later = (coverage("b", 1_795_000_100, .green), conformances("b", 1_795_000_100), unused("b", 1_795_000_100))
            let earlier = (coverage("c", 1_794_000_000, .red), conformances("c", 1_794_000_000), unused("c", 1_794_000_000))
            let found = try await database.withRollback {
                connection throws(ISO.`9075`.Error) -> ([Census.Coverage?], [Census.Conformances?], [Census.Unused?]) in
                var seen: ([Census.Coverage?], [Census.Conformances?], [Census.Unused?]) = ([], [], [])
                for (coverage, conformances, unused) in [first, later, earlier] {
                    _ = try Census.Query.Covering(coverage).run(connection)
                    _ = try Census.Query.Conforming(conformances).run(connection)
                    _ = try Census.Query.Unusing(unused).run(connection)
                    seen.0.append(try Census.Query.Coverage(repository: "stack/box").run(connection))
                    seen.1.append(try Census.Query.Conformances(repository: "stack/box").run(connection))
                    seen.2.append(try Census.Query.Unused(repository: "stack/box").run(connection))
                }
                return seen
            }
            let asked: [Census.Coverage?] = [first.0, later.0, later.0].map { held in
                Census.Coverage(
                    repository: "stack/box",
                    head: held.head,
                    platform: held.platform,
                    run: held.run,
                    at: held.at,
                    state: held.state,
                    lines: held.lines,
                    passed: held.passed,
                    functions: held.functions
                )
            }
            let answered: [Census.Conformances?] = [first.1, later.1, later.1].map { held in
                Census.Conformances(
                    repository: "stack/box",
                    head: held.head,
                    platform: held.platform,
                    run: held.run,
                    at: held.at,
                    state: held.state,
                    types: held.types,
                    answers: held.answers
                )
            }
            let listed: [Census.Unused?] = [first.2, later.2, later.2].map { held in
                Census.Unused(
                    repository: "stack/box",
                    head: held.head,
                    platform: held.platform,
                    run: held.run,
                    at: held.at,
                    dependents: held.dependents,
                    symbols: held.symbols
                )
            }
            let holds = found.0 == asked && found.1 == answered && found.2 == listed
            let expected = "\(asked) \(answered) \(listed)"
            let law =
                "a repository's coverage, conformances and unused names are the latest recorded, each row in the order given; an earlier one recorded after it is not kept, and a repository is found in any case, named as asked"
            return holds ? [] : [.init(law: law, expected: expected, actual: "\(found)")]
        }
    }

    extension Census.Laws {
        public static func roles<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            let books = GitHub.Repository.Slug(owner: "acme", name: "books")
            let tool = GitHub.Repository.Slug(owner: "acme", name: "tool")
            let reading = Census.Run.Reading(
                name: "roles",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [
                    library(.atom, "lock", products: ["Lock"], targets: ["Lock"], types: ["Lock"]),
                    library(.composition, "chart", products: ["Chart"], targets: ["Chart"], types: ["Chart", "Chart.Lock", "Lock"]),
                    library(.standard, "iso-1", products: ["ISO 1"], targets: ["ISO 1"], types: ["ISO.1"]),
                    .invented(organization: books.owner, name: books.name, class: .product, products: ["Books"], targets: ["Books"], types: ["Books", "Lock"]),
                    .invented(organization: tool.owner, name: tool.name, class: .control, products: ["Tool"], targets: ["Tool"], types: ["Lock"]),
                ]
            )
            let classes: [(GitHub.Repository.Slug, Census.Repository.Class)] = [
                (slug("lock"), .atom), (slug("chart"), .composition), (slug("iso-1"), .standard), (books, .product), (tool, .control),
            ]
            let placements = classes.map { repository, stated in
                Census.Placement(repository: repository, visibility: .public, archived: false, statement: .init(class: stated))
            }
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> [Census.Role] in
                let ingestion = try Census.Query.Ingesting(reading).run(connection)
                _ = try Census.Query.Placing(
                    .init(owners: [organization, books.owner, tool.owner], placements: placements, at: reading.at)
                )
                .run(connection)
                return try Census.Query.Roles(of: ingestion.run).run(connection)
            }
            let expected: [Census.Role] = [
                .init(holder: "stack/chart", class: .composition),
                .init(holder: "stack/iso-1", class: .standard),
                .init(
                    holder: "stack/lock",
                    class: .atom,
                    others: [
                        .init(repository: "acme/books", path: "Lock", kind: .struct),
                        .init(repository: "stack/chart", path: "Lock", kind: .struct),
                    ]
                ),
            ]
            let law =
                "a role is a placed library, by name; its others are the public top-level types of its concept that another library or a downstream repository declares; a nested type and a type of a repository that is neither are none"
            return found == expected ? [] : [.init(law: law, expected: "\(expected)", actual: "\(found)")]
        }
    }

    extension Census.Laws {
        public static func shapes<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            func typed(_ words: String, _ target: Package::Package.Target.Name, _ path: Census.Declaration.Path, generics: [String], _ results: [String]) -> Census.Revision.Facts {
                var facts = library(.atom, words, products: [.init(target.underlying)], targets: [target], types: [])
                facts.declarations.append(.init(package: package(words), target: target, path: path, generics: generics, file: "Sources/A.swift"))
                facts.members += results.enumerated().map { index, result in
                    .init(package: package(words), target: target, owner: path, kind: .let, name: "m\(index)", result: result, isStored: true, file: "Sources/A.swift")
                }
                return facts
            }
            func cased(_ words: String, _ target: Package::Package.Target.Name, _ path: Census.Declaration.Path, _ names: [String]) -> Census.Revision.Facts {
                var facts = library(.atom, words, products: [.init(target.underlying)], targets: [target], types: [])
                facts.declarations.append(.init(package: package(words), target: target, path: path, kind: .enum, cases: .init(UInt(names.count)), file: "Sources/A.swift"))
                facts.members += names.map {
                    .init(package: package(words), target: target, owner: path, kind: .case, name: $0, file: "Sources/A.swift")
                }
                return facts
            }
            let long = (0..<600).map { "caseNumber\($0)" }
            let reading = Census.Run.Reading(
                name: "shapes",
                at: .init(secondsSinceUnixEpoch: 1_795_000_000),
                revisions: [
                    typed("pair", "Pair", "Pair", generics: ["First", "Second"], ["First", "Second"]),
                    typed("couple", "Couple", "Couple", generics: ["L", "R"], ["L", "Swift.R"]),
                    typed("swap", "Swap", "Swap", generics: ["L", "R"], ["R", "L"]),
                    typed("wrap", "Wrap", "Wrap", generics: ["L"], ["L"]),
                    typed("pair-copy", "Pair Copy", "Pair", generics: ["A", "B"], ["A", "B"]),
                    cased("side", "Side", "Side", ["left", "right"]),
                    cased("hand", "Hand", "Hand", ["right", "left"]),
                    cased("turn", "Turn", "Turn", ["left", "right", "around"]),
                    cased("long", "Long", "Long", long),
                    cased("lengthy", "Lengthy", "Lengthy", long),
                ]
            )
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> Census.Shape.Rows in
                let ingestion = try Census.Query.Ingesting(reading).run(connection)
                return try Census.Query.Shapes(of: ingestion.run).run(connection)
            }
            let report = found.report(hiding: { _ in false })
            let expected: [Census.Shape] = [
                .init(
                    kind: .struct,
                    text: "$0, $1",
                    types: [
                        .init(repository: "stack/couple", path: "Couple"), .init(repository: "stack/pair", path: "Pair"),
                        .init(repository: "stack/pair-copy", path: "Pair"),
                    ]
                ),
                .init(
                    kind: .enum,
                    text: long.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.joined(separator: ", "),
                    types: [.init(repository: "stack/lengthy", path: "Lengthy"), .init(repository: "stack/long", path: "Long")]
                ),
                .init(
                    kind: .enum,
                    text: "left, right",
                    types: [.init(repository: "stack/hand", path: "Hand"), .init(repository: "stack/side", path: "Side")]
                ),
            ]
            var violations: [Violation] = []
            let law =
                "types of different repositories share a shape when their stored properties have the same types in order, generic parameters by position, or their cases the same names; one property, another order or another case is another shape"
            if report.shapes != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(report.shapes)")) }
            if !report.unread.isEmpty { violations.append(.init(law: "a run read by this reader has no unread repository", expected: "[]", actual: "\(report.unread)")) }
            let hidden = found.report(hiding: { $0 == "stack/pair" || $0 == "stack/pair-copy" || $0 == "stack/side" || $0 == "stack/long" })
            if !hidden.shapes.isEmpty {
                violations.append(.init(law: "a group that hiding leaves with one repository is not shown", expected: "[]", actual: "\(hidden.shapes)"))
            }
            return violations
        }
    }

    extension Census.Laws {
        public static func locks<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var held = library(.atom, "holder", products: ["Holder"], targets: ["Holder"], types: ["Holder"])
            held.locks = [
                .init(
                    package: package("holder"),
                    target: "Holder",
                    owner: "Holder",
                    name: "state",
                    type: "Mutex",
                    reason: "a synchronous callback reads it",
                    file: "Sources/Holder/Holder.swift",
                    line: 4
                ),
                .init(package: package("holder"), target: "Holder Tests", owner: "Holder.Probe", name: "seen", type: "NSLock", file: "Tests/Holder Tests/Probe.swift", line: 7),
            ]
            var hidden = library(.atom, "keeper", products: ["Keeper"], targets: ["Keeper"], types: ["Keeper"])
            hidden.locks = [.init(package: package("keeper"), target: "Keeper", owner: "", name: "shared", type: "Lock", file: "Sources/Keeper/Keeper.swift")]
            let reading = Census.Run.Reading(name: "locks", at: .init(secondsSinceUnixEpoch: 1_795_000_000), revisions: [hidden, held])
            let found = try await database.withRollback { connection throws(ISO.`9075`.Error) -> Census.Lock.Report in
                let ingestion = try Census.Query.Ingesting(reading).run(connection)
                return try Census.Query.Locks(of: ingestion.run).run(connection)
            }
            let expected: [Census.Lock.Entry] = [
                .init(repository: "stack/holder", owner: "Holder", name: "state", type: "Mutex", reason: "a synchronous callback reads it", file: "Sources/Holder/Holder.swift", line: 4),
                .init(repository: "stack/holder", owner: "Holder.Probe", name: "seen", type: "NSLock", isInTests: true, file: "Tests/Holder Tests/Probe.swift", line: 7),
                .init(repository: "stack/keeper", owner: "", name: "shared", type: "Lock", file: "Sources/Keeper/Keeper.swift"),
            ]
            var violations: [Violation] = []
            let law =
                "every stored lock of a run is listed with its repository, enclosing type, name, lock type and reason, by repository with sources before tests; a lock of a test target is in tests"
            if found.locks != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(found.locks)")) }
            if !found.unread.isEmpty { violations.append(.init(law: "a run read by this reader has no unread repository", expected: "[]", actual: "\(found.unread)")) }
            let one = found.filtered(hiding: { $0 == "stack/keeper" }, repository: "stack/Holder")
            if one.locks != Swift.Array(expected.prefix(2)) {
                violations.append(.init(law: "the locks of one repository are its own, whatever the case of its name", expected: "\(expected.prefix(2))", actual: "\(one.locks)"))
            }
            let rest = found.filtered(hiding: { $0 == "stack/keeper" })
            if rest.locks.contains(where: { $0.repository == "stack/keeper" }) {
                violations.append(.init(law: "a lock of a hidden repository is not shown", expected: "\(expected.prefix(2))", actual: "\(rest.locks)"))
            }
            return violations
        }
    }
#endif
