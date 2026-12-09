#if Inventory
    public import Census
    public import GitHub
    import IETF_RFC_3339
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

        /// The allocation counts: `{"counts": [...], "uncounted": [...], "hops": [...]}`, by repository, target and
        /// call, by repository, reason, target and declaration, and by repository.
        public init(allocations: Census.Allocations) {
            self = .object([
                ("counts", .array(allocations.counts.map(JSON.init))),
                ("uncounted", .array(allocations.uncounted.map(JSON.init))),
                ("hops", .array(allocations.hops.map(JSON.init))),
            ])
        }

        /// The catalogue: `{"packages": [...]}`, by class and then by name.
        public init(catalogue: Census.Catalogue) {
            self = .object([("packages", .array(catalogue.entries.map { JSON($0) }))])
        }

        /// One library of the catalogue: its `repository`, `name`, `class` and `depth`, its `description` or null, the library
        /// `products` it vends, the libraries it `takes` and those it is `taken` by; with `licence`, what is said of
        /// its licence and where that licence is.
        public init(_ entry: Census.Catalogue.Entry, licence: Census.Catalogue.Licence? = nil) {
            self = .object([
                ("repository", .string(entry.repository.underlying)),
                ("name", .string(entry.name)),
                ("class", .string(entry.class.description)),
                ("depth", .number(entry.depth)),
                ("description", entry.description.map(JSON.string) ?? .null),
                ("products", .array(entry.products.map(JSON.string))),
                ("takes", .array(entry.takes.map { .string($0.underlying) })),
                ("taken", .array(entry.taken.map { .string($0.underlying) })),
            ] + (licence.map { [("licence", JSON.object([("text", .string($0.text)), ("address", .string($0.address))]))] } ?? []))
        }

        /// How the catalogue's libraries stand: `{"packages": n, "work": n, "platforms": [...]}`, each platform with its
        /// `kind` and how many repositories are `green`, `red`, `excepted` and `unchecked`.
        public init(status: Census.Status) {
            self = .object([
                ("packages", .number(Int(clamping: status.packages))),
                ("work", .number(Int(clamping: status.work))),
                (
                    "platforms",
                    .array(
                        status.platforms.map { platform in
                            .object([
                                ("kind", .string(platform.kind.description)),
                                ("green", .number(Int(clamping: platform.green))),
                                ("red", .number(Int(clamping: platform.red))),
                                ("excepted", .number(Int(clamping: platform.excepted))),
                                ("unchecked", .number(Int(clamping: platform.unchecked))),
                            ])
                        }
                    )
                ),
            ])
        }

        /// Whether each repository is ready for its tag: `{"ready": [...]}`, by repository.
        public init(ready: [Census.Readiness]) {
            self = .object([("ready", .array(ready.map(JSON.init)))])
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

        /// The page of one repository: its work list's `items`, its latest `checks` and `lint` counts, and, when it is
        /// placed, its `placement`.
        public init(_ worklist: Census.Worklist, checks: [Census.Check], lint: [Census.Lint], placement: Census.Placement? = nil) {
            var fields: [(Swift.String, JSON)] = [
                ("items", .array(worklist.items.map(JSON.init))),
                ("checks", .array(checks.map(JSON.init))),
                ("lint", .array(lint.map(JSON.init))),
            ]
            if let placement { fields.append(("placement", JSON(placement))) }
            self = .object(fields)
        }

        /// census's inventory: `{"owners": [...], "placement": [...]}`, the owners of the repositories it holds and each
        /// repository, by owner and then by name.
        public init(placement: [Census.Placement]) {
            var owners: [Swift.String] = []
            for placement in placement where !owners.contains(placement.repository.owner.underlying.lowercased()) {
                owners.append(placement.repository.owner.underlying.lowercased())
            }
            self = .object([("owners", .array(owners.map(JSON.string))), ("placement", .array(placement.map(JSON.init)))])
        }

        /// Top-layer thinning opportunities: `{"repositories": [...], "imports": [...]}`.
        public init(thinning: Census.Thinning) {
            self = .object([
                ("repositories", .array(thinning.repositories.map(JSON.init))),
                ("imports", .array(thinning.imports.map(JSON.init))),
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

        /// A top-heavy downstream repository: `repository`, `class`, `rootLines`, `leafLines`, `rootTargets`,
        /// `leafTargets`, `signal`.
        public init(_ repository: Census.Thinning.Repository) {
            self.init([
                ("repository", .text(repository.repository.underlying)),
                ("class", .init(word: repository.class)),
                ("rootLines", .number(Int(clamping: repository.rootLines))),
                ("leafLines", .number(Int(clamping: repository.leafLines))),
                ("rootTargets", .number(Int(clamping: repository.rootTargets))),
                ("leafTargets", .number(Int(clamping: repository.leafTargets))),
                ("signal", .text(repository.signal)),
            ])
        }

        /// A low-level module imported repeatedly across downstream repositories: `module`, `kind`, `depth` (null for
        /// frameworks), `repositories`, `targets`, `files`.
        public init(_ repeated: Census.Thinning.RepeatedImport) {
            self.init([
                ("module", .text(repeated.module)),
                ("kind", .init(word: repeated.kind)),
                ("depth", repeated.depth.map { .number($0) } ?? .absent),
                ("repositories", .list(repeated.repositories.map(\.underlying))),
                ("targets", .number(Int(clamping: repeated.targets))),
                ("files", .number(Int(clamping: repeated.files))),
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

        /// A kind package: `package`, `parent`, `standing`, which is fold, cycle or class, and, for one that folds,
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

        /// A repository of census's inventory: `repository` as `owner/name`, `owner`, `visibility` (public, private or
        /// internal), whether it is `archived`, its `class`, null when none is stated; its `description`, left out when
        /// none is stated; what else is stated of it, each left out when nothing is: `readme` (its README's family),
        /// `platforms` (a list), `embedded-target`, `upstream`, `matches` and `ci`; and its `depth` in the latest run,
        /// left out when it has none.
        public init(_ placement: Census.Placement) {
            let statement = placement.statement
            var fields: [(Swift.String, Census.Inventory.Field)] = [
                ("repository", .text(placement.repository.description)),
                ("owner", .text(placement.repository.owner.underlying)),
                ("visibility", .init(word: placement.visibility)),
                ("archived", .flag(placement.archived)),
                ("class", statement.class.map { .init(word: $0) } ?? .absent),
            ]
            if let description = placement.description { fields.append(("description", .text(description))) }
            if let readme = statement.readme { fields.append(("readme", .text(readme))) }
            if !statement.platforms.isEmpty { fields.append(("platforms", .list(statement.platforms))) }
            if let target = statement.embeddedTarget { fields.append(("embedded-target", .text(target))) }
            if let upstream = statement.upstream { fields.append(("upstream", .text(upstream))) }
            if let matches = statement.matches { fields.append(("matches", .text(matches))) }
            if let ci = statement.ci { fields.append(("ci", .text(ci))) }
            if let depth = placement.depth { fields.append(("depth", .number(depth))) }
            self.init(fields)
        }

        /// A listing as a document: the `owners` it lists, `at` in seconds since the Unix epoch, whether it is
        /// `complete`, and its `placements`, each as a page's row.
        public init(_ listing: Census.Placement.Listing) {
            self = .object([
                ("owners", .array(listing.owners.map { .string($0.underlying) })),
                ("at", .number(Int(clamping: listing.at.seconds))),
                ("complete", .bool(listing.complete)),
                ("placements", .array(listing.placements.map(JSON.init))),
            ])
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

        /// A counted call: `repository`, `head`, `target`, `call`, `count`, `expected`, `state` (`held` or `over`), `run`,
        /// and `at`.
        public init(_ count: Census.Allocation.Count) {
            self.init([
                ("repository", .text(count.repository.underlying)),
                ("head", .text(count.head.rawValue)),
                ("target", .text(count.target)),
                ("call", .text(count.call)),
                ("count", .number(Int(clamping: count.count))),
                ("expected", .number(Int(clamping: count.expected))),
                ("state", .text(count.held ? "held" : "over")),
                ("run", .text(count.run)),
                ("at", .number(Int(clamping: count.at.seconds))),
            ])
        }

        /// A hop count: `repository`, `head`, `functions`, `switches`, `spawns`, `unknown`, `neither`, `run`, and `at`.
        public init(_ count: Census.Hop.Count) {
            self.init([
                ("repository", .text(count.repository.underlying)),
                ("head", .text(count.head.rawValue)),
                ("functions", .number(Int(clamping: count.functions))),
                ("switches", .number(Int(clamping: count.switches))),
                ("spawns", .number(Int(clamping: count.spawns))),
                ("unknown", .number(Int(clamping: count.unknown))),
                ("neither", .number(Int(clamping: count.neither))),
                ("run", .text(count.run)),
                ("at", .number(Int(clamping: count.at.seconds))),
            ])
        }

        /// A declaration not counted: `repository`, `head`, `target`, `declaration`, `reason`, `run`, and `at`.
        public init(_ uncounted: Census.Allocation.Uncounted) {
            self.init([
                ("repository", .text(uncounted.repository.underlying)),
                ("head", .text(uncounted.head.rawValue)),
                ("target", .text(uncounted.target)),
                ("declaration", .text(uncounted.declaration)),
                ("reason", .text(uncounted.reason)),
                ("run", .text(uncounted.run)),
                ("at", .number(Int(clamping: uncounted.at.seconds))),
            ])
        }

        /// A repository's readiness: `repository`, `head` (absent when none is read), `ready`, and what is `missing`.
        public init(_ readiness: Census.Readiness) {
            self = .object([
                ("repository", .string(readiness.repository.underlying)),
                ("head", readiness.head.map { .string($0.rawValue) } ?? .null),
                ("ready", .bool(readiness.isReady)),
                ("missing", .array(readiness.missing.map(JSON.string))),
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
                ("runnerSeconds", sweep.ran.map { .number(Int(clamping: $0)) } ?? .absent),
                ("waitSeconds", sweep.waited.map { .number(Int(clamping: $0)) } ?? .absent),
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
                ("buildSeconds", number(job.build)),
                ("testSeconds", number(job.test)),
                ("rounds", number(job.rounds)),
                ("seconds", number(job.seconds)),
                ("queued", time(job.queued)),
                ("started", time(job.started)),
                ("completed", time(job.completed)),
                ("waitSeconds", job.waited.map { .number(Int(clamping: $0)) } ?? .absent),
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
                ("medianTestSeconds", number(day.median)),
                ("longestTestSeconds", number(day.longest)),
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

    extension JSON {
        /// The record of the sweep `work` describes, as the census reads it (``Census/Sweep/init(parsing:organization:)``):
        /// its `platform`, `run`, `started`, `finished`, `partial`, `rule`, `swift` and `image`, its `jobs`, the
        /// `counts` of its outcomes by state, the `heads` it read, its `parts` with their timings and their jobs'
        /// times, its `results` (``Census/Sweep/Work/outcomes``), its `lint`, and its two gates, `allocations` and
        /// `validate`, one object per repository each, by name. The toolchain is the first part's
        /// that names one. A job whose name ends in a part's id in parentheses, `sweep / Part (linux-1)`, is that
        /// part's job.
        public init(record work: Census.Sweep.Work) {
            let outcomes = work.outcomes
            let jobs = work.jobs.map(JSON.init(job:))
            let parts: [JSON] = (work.plan["parts"].array ?? []).map { part in
                let id = Swift.String(part["id"])
                var row: [(Swift.String, JSON)] = [
                    ("id", part["id"]),
                    ("tested", .number(part["tested"].array?.count ?? 0)),
                    ("members", .number(part["members"].array?.count ?? 0)),
                    ("files", part["files"]),
                ]
                if let timing = work.timings.first(where: { Swift.String($0["part"]) == id }) {
                    row = Self.merged(row, timing.object?.map { ($0.key, $0.value) } ?? [])
                }
                let job = jobs.first { Swift.String($0["part"]) == id }
                row = Self.merged(row, ["queued", "started", "completed", "conclusion"].map { ($0, job?[$0] ?? .null) })
                return .object(row.filter { $0.0 != "part" })
            }
            var counts: [Swift.String: Swift.Int] = [:]
            for outcome in outcomes { counts[Swift.String(outcome["state"]), default: 0] += 1 }
            func first(_ key: Swift.String) -> Swift.String {
                work.toolchains.lazy.map { Swift.String($0[key]) }.first { !$0.isEmpty } ?? ""
            }
            self = .object([
                ("platform", .string(work.platform)),
                ("run", .string(work.run)),
                ("started", .string(work.started)),
                ("finished", .string(work.finished)),
                ("partial", .bool(work.partial)),
                ("rule", .string(work.rule)),
                ("swift", .string(first("swift"))),
                ("image", .string(first("image"))),
                ("jobs", .array(jobs)),
                ("counts", .object(counts.keys.sorted().map { ($0, .number(counts[$0] ?? 0)) })),
                ("heads", .object(work.heads.map { (Swift.String($0["name"]), $0["sha"]) })),
                ("parts", .array(parts)),
                ("results", .array(outcomes)),
                ("lint", .init(lint: work.lint)),
                ("allocations", .array(work.allocations.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("validate", .array(work.validate.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
                ("hops", .array(work.hops.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
            ])
        }

        /// A job of the run as the record keeps it: `name`, `queued`, `started`, `completed` in RFC 3339 or null,
        /// `conclusion` and `runner` or null, and the `part` its name ends in, or null.
        public init(job: GitHub.Workflow.Run.Job) {
            self = .object([
                ("name", .string(job.name)),
                ("queued", job.queued.map { .string($0.description) } ?? .null),
                ("started", job.started.map { .string($0.description) } ?? .null),
                ("completed", job.completed.map { .string($0.description) } ?? .null),
                ("conclusion", job.conclusion.map { .string(Self.word(of: $0)) } ?? .null),
                ("runner", job.runner.map(JSON.string) ?? .null),
                ("part", Self.part(of: job.name).map(JSON.string) ?? .null),
            ])
        }

        /// The word GitHub names `conclusion` with.
        static func word(of conclusion: GitHub.Workflow.Run.Job.Conclusion) -> Swift.String {
            switch conclusion {
            case .success: "success"
            case .failure: "failure"
            case .cancelled: "cancelled"
            case .skipped: "skipped"
            case .neutral: "neutral"
            case .timedOut: "timed_out"
            case .actionRequired: "action_required"
            }
        }

        /// The lint of a record: how many `repositories` it read and `measured`, the sum of their `findings`, how many
        /// had a `package_status` other than 0 (`package_failed`), and the `results`, by name.
        public init(lint results: [JSON]) {
            var findings = 0
            for result in results {
                for (_, count) in result["findings"].object ?? [] { findings += Swift.Int(count) ?? 0 }
            }
            self = .object([
                ("repositories", .number(results.count)),
                ("measured", .number(results.count { Swift.Bool($0["measured"]) == true })),
                ("findings", .number(findings)),
                ("package_failed", .number(results.count { Swift.Int($0["package_status"]) != 0 })),
                ("results", .array(results.sorted { Swift.String($0["name"]) < Swift.String($1["name"]) })),
            ])
        }

        // swift-linter:disable:next raw concept
        // REASON: a path inside the platform's branch, written with / on every platform, not a path on this machine.
        /// The state of the platform after the sweep `work` describes, whose record is at `file` under the branch:
        /// unless the sweep was partial, the `heads` it read and when it `started`; the `record`; each repository it
        /// found green, with its `sha` and the `run`, under `green`; each repository the lint read under `lint`,
        /// as its head and the commit of rule that linted it; and each repository whose hops it counted under `hops`,
        /// as the key of that count. A probe changes no state: its state is `state` as it
        /// was. A state that is no object starts empty.
        public init(state: JSON, after work: Census.Sweep.Work, record file: Swift.String) {
            guard !work.probe else {
                self = state
                return
            }
            var members = state.object?.map { ($0.key, $0.value) } ?? [("heads", .object([])), ("green", .object([]))]
            if !work.partial {
                members = Self.merged(
                    members,
                    [
                        ("heads", .object(work.heads.map { (Swift.String($0["name"]), $0["sha"]) })),
                        ("started", .string(work.started)),
                    ]
                )
            }
            members = Self.merged(members, [("record", .string(file))])
            let green: [(Swift.String, JSON)] = work.outcomes
                .filter { Swift.String($0["state"]) == "green" }
                .map { (Swift.String($0["name"]), .object([("sha", $0["sha"]), ("run", .string(work.run))])) }
            members = Self.merged(members, [("green", .object(Self.merged(Self.members(members, "green"), green)))])
            if !work.lint.isEmpty {
                let linted: [(Swift.String, JSON)] = work.lint.map {
                    (Swift.String($0["name"]), .string("\(Swift.String($0["sha"])) \(work.rule)"))
                }
                members = Self.merged(members, [("lint", .object(Self.merged(Self.members(members, "lint"), linted)))])
            }
            let counted: [(Swift.String, JSON)] = work.hops
                .filter { Swift.String($0["state"]) == "green" && !Swift.String($0["key"]).isEmpty }
                .map { (Swift.String($0["name"]), $0["key"]) }
            if !counted.isEmpty {
                members = Self.merged(members, [("hops", .object(Self.merged(Self.members(members, "hops"), counted)))])
            }
            self = .object(members)
        }

        /// The members of `object` with each of `members` set: a key it holds keeps its place, a new key comes last.
        static func merged(_ object: [(Swift.String, JSON)], _ members: [(Swift.String, JSON)]) -> [(Swift.String, JSON)] {
            var result = object
            for (key, value) in members {
                if let index = result.firstIndex(where: { $0.0 == key }) {
                    result[index].1 = value
                } else {
                    result.append((key, value))
                }
            }
            return result
        }

        /// The members of the object under `key` among `members`; none when there is no object there.
        static func members(_ members: [(Swift.String, JSON)], _ key: Swift.String) -> [(Swift.String, JSON)] {
            members.first { $0.0 == key }?.1.object?.map { ($0.key, $0.value) } ?? []
        }

        /// The part a job's name ends in, in parentheses with no comma: `linux-1` of `sweep / Part (linux-1)`.
        static func part(of name: Swift.String) -> Swift.String? {
            guard name.hasSuffix(")"), let open = name.lastIndex(of: "(") else { return nil }
            let part = name[name.index(after: open)..<name.index(before: name.endIndex)]
            guard !part.isEmpty, !part.contains(","), !part.contains("("), !part.contains(")") else { return nil }
            return Swift.String(part)
        }
    }
#endif
