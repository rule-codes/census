public import Time

extension Census {
    public struct Exception: Hashable, Sendable {
        public let kind: Census.Check.Kind
        public let issue: Issue
        public let who: String
        public let at: Time.Instant?

        public init(kind: Census.Check.Kind, issue: Issue, who: String, at: Time.Instant? = nil) {
            self.kind = kind
            self.issue = issue
            self.who = who
            self.at = at
        }
    }
}

extension Census.Exception {
    public func at(_ instant: Time.Instant) -> Self {
        .init(kind: kind, issue: issue, who: who, at: instant)
    }
}
