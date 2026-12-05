public import Cardinal
public import Git
public import Time

extension Census {
    /// What one sweep found of one repository: the check of its head, why it is not green, how many tests ran and how
    /// long they took. A check is the latest result of a head; a result is kept per sweep, for 14 days.
    public struct Result: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let kind: Census.Check.Kind
        public let state: Census.Check.State
        /// Why the result is not green, as a word; none for a green or excepted result.
        public let reason: Reason?
        /// What the sweep said about it; empty for a green result once stored.
        public let detail: String
        /// How many tests ran, when the sweep counted them.
        public let tests: Cardinal?
        /// The seconds of its tests inside the composed run: the longest test case of its modules, or the time of its
        /// run alone. Tests of one run overlap, so this is a signal of a slow package, not the measure of record.
        public let testSeconds: Cardinal?
        /// The seconds of the package's own resolve, build and tests, on the sweeps that build each package alone.
        public let seconds: Cardinal?
        /// The address of the workflow run.
        public let run: String
        /// When the sweep finished.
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
    /// The check this result makes: its state of its head, from this sweep.
    public var check: Census.Check {
        .init(repository: repository, head: head, kind: kind, state: state, detail: detail, run: run, at: at)
    }
}
