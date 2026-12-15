public import Time

extension Census {
    public struct Sweep: Hashable, Sendable {
        public let kind: Census.Check.Kind
        public let run: String
        public let started: Time.Instant?
        public let at: Time.Instant
        public let partial: Bool
        public let rule: String
        public let swift: String
        public let image: String
        public let jobs: [Job]
        public let results: [Census.Result]
        public let lint: [Census.Lint]
        public let rules: [Census.Lint.Count]
        public let gates: [Census.Check]
        public let counts: [Census.Allocation.Count]
        public let uncounted: [Census.Allocation.Uncounted]
        public let hops: [Census.Hop.Count]
        public let hidden: [Census.Hidden.Count]
        public let entries: [Census.Hidden.Entry]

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
            hops: [Census.Hop.Count] = [],
            hidden: [Census.Hidden.Count] = [],
            entries: [Census.Hidden.Entry] = []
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
            self.hidden = hidden
            self.entries = entries
        }
    }
}

extension Census.Sweep {
    public var checks: [Census.Check] { .init(checks: self) }
}

extension Array where Element == Census.Check {
    init(checks sweep: Census.Sweep) {
        self = sweep.results.map(\.check) + sweep.gates
    }
}
