public import Time

extension Census {
    /// What one sweep recorded: one workflow run that built and tested every repository on one kind of build, and on
    /// some Linux sweeps also counted each repository's lint findings, by tool and by rule, and checked its two gates,
    /// `allocations` and `validate`, with the allocation counts of its public calls.
    public struct Sweep: Hashable, Sendable {
        public let kind: Census.Check.Kind
        /// The address of the workflow run.
        public let run: String
        /// When it started; none on a record that does not say.
        public let started: Time.Instant?
        /// When it finished.
        public let at: Time.Instant
        /// Whether a part was cancelled or got no runner.
        public let partial: Bool
        /// The commit of rule it ran; empty when the record does not say.
        public let rule: String
        /// The line `swift --version` printed; empty when the record does not say.
        public let swift: String
        /// The image or runner it ran on; empty when the record does not say.
        public let image: String
        public let jobs: [Job]
        public let results: [Census.Result]
        public let lint: [Census.Lint]
        /// The count of each rule of each measured lint, by repository.
        public let rules: [Census.Lint.Count]
        /// The checks of the two gates, `allocations` and `validate`, which are no result of the sweep's kind.
        public let gates: [Census.Check]
        /// Each public call counted, and each declaration not counted, of the repositories whose allocations it checked.
        public let counts: [Census.Allocation.Count]
        public let uncounted: [Census.Allocation.Uncounted]
        /// The hop count of each repository whose hops it counted, on macOS.
        public let hops: [Census.Hop.Count]

        public init(
            kind: Census.Check.Kind,
            run: String,
            started: Time.Instant? = nil,
            at: Time.Instant,
            partial: Bool = false,
            rule: String = "",
            swift: String = "",
            image: String = "",
            jobs: [Job] = [],
            results: [Census.Result],
            lint: [Census.Lint],
            rules: [Census.Lint.Count] = [],
            gates: [Census.Check] = [],
            counts: [Census.Allocation.Count] = [],
            uncounted: [Census.Allocation.Uncounted] = [],
            hops: [Census.Hop.Count] = []
        ) {
            self.kind = kind
            self.run = run
            self.started = started
            self.at = at
            self.partial = partial
            self.rule = rule
            self.swift = swift
            self.image = image
            self.jobs = jobs
            self.results = results
            self.lint = lint
            self.rules = rules
            self.gates = gates
            self.counts = counts
            self.uncounted = uncounted
            self.hops = hops
        }
    }
}

extension Census.Sweep {
    /// The checks its results make, and the checks of its gates.
    public var checks: [Census.Check] { results.map(\.check) + gates }
}
