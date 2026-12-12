public import Time

extension Census.Sweep {
    public struct Plan: Hashable, Sendable {
        public let kind: Census.Check.Kind
        public let run: String
        public let started: Time.Instant
        public let parts: [Part]

        public init(kind: Census.Check.Kind, run: String, started: Time.Instant, parts: [Part]) {
            self.kind = kind
            self.run = run
            self.started = started
            self.parts = parts
        }
    }
}

extension Census.Sweep.Plan {
    public init(_ plan: Self, showing shows: (Census.Repository.ID) -> Bool) {
        self.init(
            kind: plan.kind,
            run: plan.run,
            started: plan.started,
            parts: plan.parts.map { .init(id: $0.id, repositories: $0.repositories.filter(shows)) }
        )
    }
}
