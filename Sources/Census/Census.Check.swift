public import Git
public import Time

extension Census {
    public struct Check: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let kind: Kind
        public let state: State
        public let since: Time.Instant
        public let detail: String
        public let run: String
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            kind: Kind,
            state: State,
            since: Time.Instant? = nil,
            detail: String,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.kind = kind
            self.state = state
            self.since = since ?? at
            self.detail = detail
            self.run = run
            self.at = at
        }
    }
}
