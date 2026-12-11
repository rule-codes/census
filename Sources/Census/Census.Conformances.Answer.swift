extension Census.Conformances {
    // UNFROZEN: A record of fields still being designed.
    public struct Answer: Hashable, Sendable {
        public let target: String
        public let type: String
        public let conformance: String
        public let state: String
        public let frozen: Bool
        public let generic: Bool
        public let finding: String
        public let message: String

        public init(
            target: String,
            type: String,
            conformance: String,
            state: String,
            frozen: Bool = false,
            generic: Bool = false,
            finding: String = "",
            message: String = ""
        ) {
            self.target = target
            self.type = type
            self.conformance = conformance
            self.state = state
            self.frozen = frozen
            self.generic = generic
            self.finding = finding
            self.message = message
        }
    }
}
