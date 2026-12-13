public import Cardinal
public import Git
public import Time

extension Census.Allocation {
    public struct Count: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let target: String
        public let call: String
        public let count: Cardinal
        public let expected: Cardinal
        public let held: Bool
        public let run: String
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
