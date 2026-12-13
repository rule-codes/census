public import Cardinal

extension Census.Coverage {
    public struct Lines: Hashable, Sendable {
        public let total: Cardinal
        public let executed: Cardinal

        public init(total: Cardinal, executed: Cardinal) {
            self.total = total
            self.executed = executed
        }
    }
}
