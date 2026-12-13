public import Cardinal

extension Census.Status {
    public struct Platform: Hashable, Sendable {
        public let kind: Census.Check.Kind
        public let green: Cardinal
        public let red: Cardinal
        public let excepted: Cardinal
        public let unchecked: Cardinal

        public init(
            kind: Census.Check.Kind,
            green: Cardinal,
            red: Cardinal,
            excepted: Cardinal,
            unchecked: Cardinal
        ) {
            self.kind = kind
            self.green = green
            self.red = red
            self.excepted = excepted
            self.unchecked = unchecked
        }
    }
}
