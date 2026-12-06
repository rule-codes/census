#if Inventory
    public import Census
    public import JSON
    import Cardinal
    import Git
    import Tagged
    import Time

    /// The JSON copies of the census's pages: each a list of the rows its command prints, under one name.
    extension JSON {
        /// A work list: `{"items": [...]}`, each item as `census worklist` prints it.
        public init(_ worklist: Census.Worklist) {
            self = .object([("items", .array(worklist.items.map(JSON.init)))])
        }

        /// Findings: `{"findings": [...]}`, each as `census findings` prints it.
        public init(findings: [Census.Finding]) {
            self = .object([("findings", .array(findings.map(JSON.init)))])
        }

        /// Runs, oldest first: `{"runs": [...]}`, each as `census runs` prints it.
        public init(runs: [Census.Run]) {
            self = .object([("runs", .array(runs.map(JSON.init)))])
        }

        /// The latest checks: `{"checks": [...]}`, by repository and then by kind.
        public init(checks: [Census.Check]) {
            self = .object([("checks", .array(checks.map(JSON.init)))])
        }

        /// The latest lint counts: `{"lint": [...]}`, by repository and then by tool.
        public init(lint: [Census.Lint]) {
            self = .object([("lint", .array(lint.map(JSON.init)))])
        }

        /// The lint counts by rule: `{"totals": [...], "counts": [...]}`, the fleet's totals the most findings first.
        public init(rules: Census.Lint.Rules) {
            self = .object([("totals", .array(rules.totals.map(JSON.init))), ("counts", .array(rules.counts.map(JSON.init)))])
        }

        /// The sweeps kept, newest first: `{"database": <bytes or null>, "sweeps": [...]}`.
        public init(sweeps: Census.Sweeps) {
            self = .object([
                ("database", sweeps.database.map { .number(Int(clamping: $0)) } ?? JSON.null),
                ("sweeps", .array(sweeps.sweeps.map(JSON.init))),
            ])
        }

        /// The latest results of the harness: `{"harness": [...]}`, by repository and then by tool.
        public init(harness: [Census.Harness.Result]) {
            self = .object([("harness", .array(harness.map(JSON.init)))])
        }

        /// The trait sets of one repository's manifests: `{"traits": [...]}`, one object per manifest and
        /// dependency with the traits it `named`, the products it takes that are `required` to have one of their
        /// traits named, and the traits it names but does not `need`.
        public init(traits: [Census.Traits.Derived]) {
            self = .object([
                (
                    "traits",
                    .array(
                        traits.map { derived in
                            .object([
                                ("package", .string(derived.package.underlying)),
                                ("dependency", .string(derived.dependency.identity.underlying)),
                                ("from", .string(derived.from.underlying)),
                                ("named", .array(derived.named.map(JSON.string))),
                                (
                                    "required",
                                    .array(
                                        derived.required.map { requirement in
                                            .object([
                                                ("product", .string(requirement.product)),
                                                ("target", .string(requirement.target.underlying)),
                                                ("traits", .array(requirement.traits.map(JSON.string))),
                                                ("named", .bool(requirement.isNamed)),
                                            ])
                                        }
                                    )
                                ),
                                ("unneeded", .array(derived.unneeded.map(JSON.string))),
                            ])
                        }
                    )
                )
            ])
        }

        /// The results of one repository, newest first: `{"results": [...]}`.
        public init(results: [Census.Result]) {
            self = .object([("results", .array(results.map(JSON.init)))])
        }

        /// The days of one repository, newest first: `{"days": [...]}`.
        public init(days: [Census.Result.Day]) {
            self = .object([("days", .array(days.map(JSON.init)))])
        }

        /// The page of one repository: its work list's `items`, and its latest `checks` and `lint` counts.
        public init(_ worklist: Census.Worklist, checks: [Census.Check], lint: [Census.Lint]) {
            self = .object([
                ("items", .array(worklist.items.map(JSON.init))),
                ("checks", .array(checks.map(JSON.init))),
                ("lint", .array(lint.map(JSON.init))),
            ])
        }
    }

    /// What a command prints, one flat object per line: the same spelling as a table's row.
    extension JSON {
        /// A finding: `rule`, `package`, `detail`.
        public init(_ finding: Census.Finding) {
            self.init([
                ("rule", .init(word: finding.rule)),
                ("package", .text(finding.package.underlying)),
                ("detail", .text(finding.detail)),
            ])
        }

        /// An item of the work list: `rule` for a finding or `signal` for a signal of the sweeps, then `package`,
        /// `action`, `detail`.
        public init(_ item: Census.Worklist.Item) {
            let source: (Swift.String, Census.Inventory.Field) =
                switch item.source {
                case .rule(let rule): ("rule", .init(word: rule))
                case .signal(let signal): ("signal", .init(word: signal))
                }
            self.init([
                source,
                ("package", .text(item.package.underlying)),
                ("action", .text(item.action)),
                ("detail", .text(item.detail)),
            ])
        }

        /// A kind package: `package`, `parent`, `standing`, which is fold, cycle or layer, and, for one that folds,
        /// the `round` in which it does.
        public init(_ kind: Census.Kind) {
            var fields: [(Swift.String, Census.Inventory.Field)] = [
                ("package", .text(kind.package.underlying)),
                ("parent", .text(kind.parent.underlying)),
                ("standing", .init(word: kind.standing)),
            ]
            if let round = kind.round { fields.append(("round", .number(Int(clamping: round)))) }
            self.init(fields)
        }

        /// A stored run: `run`, `name`, and `at` in seconds since the Unix epoch.
        public init(_ run: Census.Run) {
            self.init([
                ("run", .number(run.id.underlying)),
                ("name", .text(run.name)),
                ("at", .number(Int(clamping: run.at.seconds))),
            ])
        }

        /// A check: `repository`, `head`, `kind`, `state`, `since`, `detail`, `run`, and `at`, the times in seconds since
        /// the Unix epoch.
        public init(_ check: Census.Check) {
            self.init([
                ("repository", .text(check.repository.underlying)),
                ("head", .text(check.head.rawValue)),
                ("kind", .init(word: check.kind)),
                ("state", .init(word: check.state)),
                ("since", .number(Int(clamping: check.since.seconds))),
                ("detail", .text(check.detail)),
                ("run", .text(check.run)),
                ("at", .number(Int(clamping: check.at.seconds))),
            ])
        }

        /// A lint count: `repository`, `head`, `tool`, whether it was `measured`, its `findings` (errors and
        /// warnings; null when not measured) and `notes`, `run`, and `at` in seconds since the Unix epoch.
        public init(_ lint: Census.Lint) {
            self.init([
                ("repository", .text(lint.repository.underlying)),
                ("head", .text(lint.head.rawValue)),
                ("tool", .init(word: lint.tool)),
                ("measured", .flag(lint.measured)),
                ("findings", lint.measured ? .number(Int(clamping: lint.findings)) : .absent),
                ("notes", .number(Int(clamping: lint.notes))),
                ("run", .text(lint.run)),
                ("at", .number(Int(clamping: lint.at.seconds))),
            ])
        }

        /// A result of the harness: `repository`, `head`, `tool`, `verdict`, `reason`, `before`, `after`, `run`, and `at`.
        public init(_ result: Census.Harness.Result) {
            self.init([
                ("repository", .text(result.repository.underlying)),
                ("head", .text(result.head.rawValue)),
                ("tool", .text(result.tool)),
                ("verdict", .text(result.verdict)),
                ("reason", .text(result.reason)),
                ("before", .number(Int(clamping: result.before))),
                ("after", .number(Int(clamping: result.after))),
                ("run", .text(result.run)),
                ("at", .number(Int(clamping: result.at.seconds))),
            ])
        }

        /// A count by rule: `repository`, `head`, `tool`, `rule`, `severity`, `findings`, `run`, and `at`.
        public init(_ count: Census.Lint.Count) {
            self.init([
                ("repository", .text(count.repository.underlying)),
                ("head", .text(count.head.rawValue)),
                ("tool", .init(word: count.tool)),
                ("rule", .text(count.rule)),
                ("severity", .init(word: count.severity)),
                ("findings", .number(Int(clamping: count.findings))),
                ("run", .text(count.run)),
                ("at", .number(Int(clamping: count.at.seconds))),
            ])
        }

        /// A fleet's total by rule: `tool`, `rule`, `severity`, `findings`, and how many `repositories` hold one.
        public init(_ total: Census.Lint.Total) {
            self.init([
                ("tool", .init(word: total.tool)),
                ("rule", .text(total.rule)),
                ("severity", .init(word: total.severity)),
                ("findings", .number(Int(clamping: total.findings))),
                ("repositories", .number(Int(clamping: total.repositories))),
            ])
        }

        /// A sweep kept: `sweep` (its number), `kind`, `run`, `started` and `at` in seconds since the Unix epoch,
        /// `partial`, `rule`, `swift`, `image`, how many `results`, `green` and `red`, the seconds its jobs held
        /// runners (`runnerSeconds`) and waited for them (`waitSeconds`), and, when one sweep is asked, its `jobs` and
        /// the lint `totals` after it.
        public init(_ sweep: Census.Sweep.Held) {
            let fields: [(Swift.String, Census.Inventory.Field)] = [
                ("sweep", .number(sweep.id.underlying)),
                ("kind", .init(word: sweep.kind)),
                ("run", .text(sweep.run)),
                ("started", sweep.started.map { .number(Int(clamping: $0.seconds)) } ?? .absent),
                ("at", .number(Int(clamping: sweep.at.seconds))),
                ("partial", .flag(sweep.partial)),
                ("rule", .text(sweep.rule)),
                ("swift", .text(sweep.swift)),
                ("image", .text(sweep.image)),
                ("results", .number(Int(clamping: sweep.results))),
                ("green", .number(Int(clamping: sweep.green))),
                ("red", .number(Int(clamping: sweep.red))),
                ("runnerSeconds", sweep.runnerSeconds.map { .number(Int(clamping: $0)) } ?? .absent),
                ("waitSeconds", sweep.waitSeconds.map { .number(Int(clamping: $0)) } ?? .absent),
            ]
            var object = fields.map { column, field in (column, field.json) }
            if !sweep.jobs.isEmpty || !sweep.totals.isEmpty {
                object.append(("jobs", .array(sweep.jobs.map(JSON.init))))
                object.append(("totals", .array(sweep.totals.map(JSON.init))))
            }
            self = .object(object)
        }

        /// A job of a sweep: `name`, `part`, what it `tested` and built (`members`, `files`), its `buildSeconds`,
        /// `testSeconds`, `rounds` and `seconds`, when it was `queued`, `started` and `completed` in seconds since the
        /// Unix epoch, its `waitSeconds` and `conclusion`; null where it has none.
        public init(_ job: Census.Sweep.Job) {
            func number(_ value: Cardinal?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0)) } ?? .absent }
            func time(_ value: Time.Instant?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0.seconds)) } ?? .absent }
            self.init([
                ("name", .text(job.name)),
                ("part", job.part.map { .text($0) } ?? .absent),
                ("tested", number(job.tested)),
                ("members", number(job.members)),
                ("files", number(job.files)),
                ("buildSeconds", number(job.buildSeconds)),
                ("testSeconds", number(job.testSeconds)),
                ("rounds", number(job.rounds)),
                ("seconds", number(job.seconds)),
                ("queued", time(job.queued)),
                ("started", time(job.started)),
                ("completed", time(job.completed)),
                ("waitSeconds", job.waitSeconds.map { .number(Int(clamping: $0)) } ?? .absent),
                ("conclusion", .text(job.conclusion)),
            ])
        }

        /// A result: `repository`, `head`, `kind`, `state`, `reason` (null when green or excepted), `detail`, `tests`,
        /// `testSeconds`, `seconds`, `run`, and `at` in seconds since the Unix epoch.
        public init(_ result: Census.Result) {
            func number(_ value: Cardinal?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0)) } ?? .absent }
            self.init([
                ("repository", .text(result.repository.underlying)),
                ("head", .text(result.head.rawValue)),
                ("kind", .init(word: result.kind)),
                ("state", .init(word: result.state)),
                ("reason", result.reason.map { .init(word: $0) } ?? .absent),
                ("detail", .text(result.detail)),
                ("tests", number(result.tests)),
                ("testSeconds", number(result.testSeconds)),
                ("seconds", number(result.seconds)),
                ("run", .text(result.run)),
                ("at", .number(Int(clamping: result.at.seconds))),
            ])
        }

        /// A day: `repository`, `kind`, `day` as `YYYY-MM-DD`, how many `sweeps`, `green` and `red`, and the
        /// `medianTestSeconds` and `longestTestSeconds`.
        public init(_ day: Census.Result.Day) {
            func number(_ value: Cardinal?) -> Census.Inventory.Field { value.map { .number(Int(clamping: $0)) } ?? .absent }
            self.init([
                ("repository", .text(day.repository.underlying)),
                ("kind", .init(word: day.kind)),
                ("day", .text(Census.Result.Day.date(day.day))),
                ("sweeps", .number(Int(clamping: day.sweeps))),
                ("green", .number(Int(clamping: day.green))),
                ("red", .number(Int(clamping: day.red))),
                ("medianTestSeconds", number(day.medianTestSeconds)),
                ("longestTestSeconds", number(day.longestTestSeconds)),
            ])
        }

        /// What an ingest did: the `run` it made, how many revisions it `stored` and how many were `known`.
        public init(_ ingestion: Census.Run.Ingestion) {
            self.init([
                ("run", .number(ingestion.run.underlying)),
                ("stored", .number(Int(clamping: ingestion.stored))),
                ("known", .number(Int(clamping: ingestion.known))),
            ])
        }

        /// How many rows of each kind a store holds, under the name of each kind's table.
        public init(_ tally: Census.Tally) {
            self.init([
                ("repositoryRevisions", .number(Int(clamping: tally.revisions))),
                ("packages", .number(Int(clamping: tally.packages))),
                ("packageDependencies", .number(Int(clamping: tally.dependencies))),
                ("products", .number(Int(clamping: tally.products))),
                ("targets", .number(Int(clamping: tally.targets))),
                ("declarations", .number(Int(clamping: tally.declarations))),
                ("packageTraits", .number(Int(clamping: tally.traits))),
                ("targetDependencies", .number(Int(clamping: tally.requirements))),
                ("imports", .number(Int(clamping: tally.imports))),
                ("failures", .number(Int(clamping: tally.failures))),
            ])
        }
    }
#endif
