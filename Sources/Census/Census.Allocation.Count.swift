public import Cardinal
public import Git
public import Time

extension Census.Allocation {
    /// How many allocations one public call of a library target made in a release build, at one head, and how many
    /// its declaration expects: it holds when it made no more than expected, and none when none is expected.
    public struct Count: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        /// The library target that declares the call.
        public let target: String
        /// The call as its declaration spells it.
        public let call: String
        public let count: Cardinal
        public let expected: Cardinal
        /// Whether the count held: `held`, or `over` when it did not.
        public let held: Bool
        /// The address of the workflow run that counted it.
        public let run: String
        /// When the sweep that counted it finished.
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            target: String,
            call: String,
            count: Cardinal,
            expected: Cardinal,
            held: Bool,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.target = target
            self.call = call
            self.count = count
            self.expected = expected
            self.held = held
            self.run = run
            self.at = at
        }
    }
}
