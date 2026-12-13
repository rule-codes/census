extension Census.Reference {
    public struct Name: Hashable, Sendable {
        public var module: String
        public var chain: Census.Declaration.Path

        public init(module: String = "", chain: Census.Declaration.Path) {
            self.module = module
            self.chain = chain
        }
    }
}

extension Census.Reference.Name {
    public init(written text: some StringProtocol) {
        if let selector = text.firstRange(of: "::") {
            self.init(module: String(text[..<selector.lowerBound]), chain: .init(dotted: text[selector.upperBound...]))
        } else {
            self.init(chain: .init(dotted: text))
        }
    }
}

extension Census.Reference.Name: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(written: value)
    }
}

extension Census.Reference.Name: CustomStringConvertible {
    public var description: String { (module.isEmpty ? "" : module + "::") + chain.description }
}
