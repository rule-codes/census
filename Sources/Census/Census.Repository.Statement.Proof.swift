public import Cardinal

extension Census.Repository.Statement {
    public struct Proof: Hashable, Sendable {
        public let tests: Cardinal
        public let passing: Cardinal

        public init?(tests: Cardinal, passing: Cardinal) {
            guard passing <= tests else { return nil }
            self.tests = tests
            self.passing = passing
        }
    }
}
