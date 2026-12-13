public import Cardinal
public import Tagged
public import Time

extension Census.Sweep {
    public struct Held: Hashable, Sendable {
        public let id: ID
        public let kind: Census.Check.Kind
        public let run: String
        public let started: Time.Instant?
        public let at: Time.Instant
        public let partial: Bool
        public let rule: String
        public let swift: String
        public let image: String
        public let results: Cardinal
        public let green: Cardinal
        public let red: Cardinal
        public let jobs: [Census.Sweep.Job]
        public let totals: [Census.Lint.Total]

        public init(
            id: ID,
            kind: Census.Check.Kind,
            run: String,
            started: Time.Instant?,
            at: Time.Instant,
            partial: Bool,
            rule: String,
            swift: String,
            image: String,
            results: Cardinal,
            green: Cardinal,
            red: Cardinal,
            jobs: [Census.Sweep.Job] = [],
            totals: [Census.Lint.Total] = []
        ) {
            self.id = id
            self.kind = kind
            self.run = run
            self.started = started
            self.at = at
            self.partial = partial
            self.rule = rule
            self.swift = swift
            self.image = image
            self.results = results
            self.green = green
            self.red = red
            self.jobs = jobs
            self.totals = totals
        }
    }
}

extension Census.Sweep {
    public typealias ID = Tagged<Census.Sweep, Int>
}

extension Census.Sweep.Held {
    public var ran: Int64? { jobs.isEmpty ? nil : jobs.compactMap(\.ran).reduce(0, +) }
    public var waited: Int64? { jobs.isEmpty ? nil : jobs.compactMap(\.waited).reduce(0, +) }

    public func with(jobs: [Census.Sweep.Job], totals: [Census.Lint.Total]) -> Self {
        .init(
            id: id,
            kind: kind,
            run: run,
            started: started,
            at: at,
            partial: partial,
            rule: rule,
            swift: swift,
            image: image,
            results: results,
            green: green,
            red: red,
            jobs: jobs,
            totals: totals
        )
    }
}
