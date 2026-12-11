extension Census.Coverage {
    // UNFROZEN: A record of fields still being designed.
    public struct Function: Hashable, Sendable {
        public let target: String
        public let name: String
        public let file: String
        public let line: Int
        public let count: Int
        public let state: State

        public init(target: String, name: String, file: String = "", line: Int = 0, count: Int = 0, state: State) {
            self.target = target
            self.name = name
            self.file = file
            self.line = line
            self.count = count
            self.state = state
        }
    }
}
