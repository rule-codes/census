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

        /// An item of the work list: `rule`, `package`, `action`, `detail`.
        public init(_ item: Census.Worklist.Item) {
            self.init([
                ("rule", .init(word: item.rule)),
                ("package", .text(item.package.underlying)),
                ("action", .init(word: item.action)),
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

        /// A lint count: `repository`, `head`, `tool`, `findings`, `run`, and `at` in seconds since the Unix epoch.
        public init(_ lint: Census.Lint) {
            self.init([
                ("repository", .text(lint.repository.underlying)),
                ("head", .text(lint.head.rawValue)),
                ("tool", .init(word: lint.tool)),
                ("findings", .number(Int(clamping: lint.findings))),
                ("run", .text(lint.run)),
                ("at", .number(Int(clamping: lint.at.seconds))),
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
