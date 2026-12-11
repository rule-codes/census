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
    public var repositories: [Census.Repository.ID] { parts.flatMap(\.repositories) }

    public func showing(_ shows: (Census.Repository.ID) -> Bool) -> Self {
        .init(
            kind: kind,
            run: run,
            started: started,
            parts: parts.map { .init(id: $0.id, repositories: $0.repositories.filter(shows)) }
        )
    }
}
