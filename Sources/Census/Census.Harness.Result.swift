public import Cardinal
public import Git
public import Time

extension Census.Harness {
    /// What the harness did in one repository: whether it kept the tool's change, why, and the findings before and
    /// after it. A kept change is a patch of the run; it is in the repository only once it was applied there.
    public struct Result: Hashable, Sendable {
        public let repository: Census.Repository.ID
        /// The head the tool ran on.
        public let head: Git.Object.ID
        public let tool: String
        /// `kept`, `discarded` or `unchanged`.
        public let verdict: String
        public let reason: String
        public let before: Cardinal
        public let after: Cardinal
        public let run: String
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            tool: String,
            verdict: String,
            reason: String,
            before: Cardinal,
            after: Cardinal,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.tool = tool
            self.verdict = verdict
            self.reason = reason
            self.before = before
            self.after = after
            self.run = run
            self.at = at
        }
    }
}
