extension Census.Unused {
    // UNFROZEN: A record of fields still being designed.
    public struct Symbol: Hashable, Sendable {
        public let module: String
        public let name: String
        public let kind: String
        public let word: String
        public let dependents: [String]

        public init(module: String, name: String, kind: String, word: String, dependents: [String] = []) {
            self.module = module
            self.name = name
            self.kind = kind
            self.word = word
            self.dependents = dependents
        }
    }
}
