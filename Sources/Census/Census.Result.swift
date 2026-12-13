public import Cardinal
public import Git
public import Time

extension Census {
    public struct Result: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let kind: Census.Check.Kind
        public let state: Census.Check.State
        public let reason: Reason?
        public let detail: String
        public let tests: Cardinal?
        public let testSeconds: Cardinal?
        public let seconds: Cardinal?
        public let run: String
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            kind: Census.Check.Kind,
            state: Census.Check.State,
            reason: Reason? = nil,
            detail: String,
            tests: Cardinal? = nil,
            testSeconds: Cardinal? = nil,
            seconds: Cardinal? = nil,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.kind = kind
            self.state = state
            self.reason = reason ?? Reason(state: state, detail: detail)
            self.detail = detail
            self.tests = tests
            self.testSeconds = testSeconds
            self.seconds = seconds
            self.run = run
            self.at = at
        }
    }
}

extension Census.Result {
    public var check: Census.Check { .init(result: self) }
}

extension Census.Check {
    init(result: Census.Result) {
        self.init(
            repository: result.repository,
            head: result.head,
            kind: result.kind,
            state: result.state,
            detail: result.detail,
            run: result.run,
            at: result.at
        )
    }
}
