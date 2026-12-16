import Tagged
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
        public let loosenings: [Census.Loosening]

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
            entries: [Census.Hidden.Entry] = [],
            loosenings: [Census.Loosening] = []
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
            self.loosenings = loosenings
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

extension Census.Sweep {
    public var header: Header {
        .init(kind: kind, run: run, started: started, at: at, partial: partial, rule: rule, swift: swift, image: image, jobs: jobs)
    }

    public var parts: [Part] {
        func key(_ repository: Census.Repository.ID) -> String { repository.underlying.lowercased() }
        let lintOf = Dictionary(grouping: lint) { key($0.repository) }
        let rulesOf = Dictionary(grouping: rules) { key($0.repository) }
        let countsOf = Dictionary(grouping: counts) { key($0.repository) }
        let uncountedOf = Dictionary(grouping: uncounted) { key($0.repository) }
        let hopsOf = Dictionary(grouping: hops) { key($0.repository) }
        let hiddenOf = Dictionary(grouping: hidden) { key($0.repository) }
        let entriesOf = Dictionary(grouping: entries) { key($0.repository) }
        let looseningsOf = Dictionary(grouping: loosenings) { key($0.repository) }
        let gated = Dictionary(grouping: gates, by: \.kind).mapValues { $0.map(\.repository) }
        var parts = results.map(Part.result)
        for repository in Self.repositories(lint.map(\.repository) + rules.map(\.repository)) {
            parts.append(.lint(repository, lintOf[key(repository)] ?? [], rulesOf[key(repository)] ?? []))
        }
        parts += gates.map(Part.check)
        let allocated = (gated[.allocations] ?? []) + counts.map(\.repository) + uncounted.map(\.repository)
        for repository in Self.repositories(allocated) {
            parts.append(.allocations(repository, countsOf[key(repository)] ?? [], uncountedOf[key(repository)] ?? []))
        }
        for repository in Self.repositories((gated[.hops] ?? []) + hops.map(\.repository)) {
            parts.append(.hops(repository, hopsOf[key(repository)] ?? []))
        }
        for repository in Self.repositories((gated[.hidden] ?? []) + hidden.map(\.repository)) {
            parts.append(.hidden(repository, hiddenOf[key(repository)] ?? [], entriesOf[key(repository)] ?? []))
        }
        for repository in Self.repositories(loosenings.map(\.repository)) {
            parts.append(.loosenings(repository, looseningsOf[key(repository)] ?? []))
        }
        return parts
    }

    static func repositories(_ named: [Census.Repository.ID]) -> [Census.Repository.ID] {
        var seen: Set<String> = []
        return named.filter { seen.insert($0.underlying.lowercased()).inserted }
    }
}
