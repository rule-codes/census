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
            let placed = Census.Run.Reading.Unsound.placements
            _ = try await store.place(.init(owners: [Census.Laws.organization], placements: placed, at: unsound.at))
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
                    jobs: [.init(name: "sweep / Part (linux-1)", part: "linux-1", tested: 2, build: 10, test: 20)],
                    results: results.map { repository, state, seconds in
                        .init(
                            repository: repository,
                            head: head,
                            kind: .linux,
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
                "results older than 14 days are removed, and their days stay",
                [try await store.results(repository: iota).map(\.run), try await store.days(repository: iota).map { "\($0.day.underlying)" }],
                [[later.run], ["1015", "1000"]]
            )
            expect("signals are of the results kept", try await store.signals(repository: iota).map(\.signal.rawValue), [])
            expect("a sweep recorded again keeps nothing new", try await store.record(first).results, 0)
            let old = sweep(at: start - 30 * day, [(iota, .red, 1)])
            expect("a sweep older than the results kept keeps no result", try await store.record(old).results, 0)
            expect(
                "a sweep older than the results kept changes no day",
                try await store.days(repository: iota).map { "\($0.day.underlying)" },
                ["1015", "1000"]
            )

            let much = sweep(at: start + 100 * day, [(iota, .green, 2)])
            _ = try await store.record(much)
            expect("days older than 90 are removed", try await store.days(repository: iota).map { "\($0.day.underlying)" }, ["1100", "1015"])
            if let id = try await store.sweeps(kind: .linux).first(where: { $0.run == first.run })?.id {
                expect("jobs older than 90 days are removed, and the sweep stays", try await store.sweeps(sweep: id).first?.jobs, [])
            } else {
                violations.append(.init(law: "a sweep is kept for good", expected: first.run, actual: "none"))
            }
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
            let lambda: Census.Repository.ID = "rule-codes/lambda"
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
            let mu: Census.Repository.ID = "rule-codes/mu"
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
#endif
