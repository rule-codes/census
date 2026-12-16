public import Time

extension Census.Sweep {
    public struct Built: Hashable, Sendable {
        public let id: ID
        public let run: String
        public let started: Time.Instant?
        public let at: Time.Instant
        public let states: [State]

        public init(id: ID, run: String, started: Time.Instant?, at: Time.Instant, states: [State]) {
            self.id = id
            self.run = run
            self.started = started
            self.at = at
            self.states = states
        }
    }
}

extension Census.Sweep.Built {
    public struct State: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: String
        public let state: Census.Check.State

        public init(repository: Census.Repository.ID, head: String, state: Census.Check.State) {
            self.repository = repository
            self.head = head
            self.state = state
        }
    }
}
