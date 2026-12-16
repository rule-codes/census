public import Cardinal

extension Census.Status {
    public struct Platform: Hashable, Sendable {
        public let kind: Census.Check.Kind
        public let green: Cardinal
        public let red: Cardinal
        public let excepted: Cardinal
        public let unexcepted: Cardinal
        public let empty: Cardinal
        public let offplatform: Cardinal
        public let unchecked: Cardinal

        public init(
            kind: Census.Check.Kind,
            green: Cardinal,
            red: Cardinal,
            excepted: Cardinal,
            unexcepted: Cardinal = 0,
            empty: Cardinal = 0,
            offplatform: Cardinal = 0,
            unchecked: Cardinal
        ) {
            self.kind = kind
            self.green = green
            self.red = red
            self.excepted = excepted
            self.unexcepted = unexcepted
            self.empty = empty
            self.offplatform = offplatform
            self.unchecked = unchecked
        }
    }
}
