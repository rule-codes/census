extension Census.Reference {
    /// A type name as code writes it: a chain of names, generic arguments dropped, after a `Module::` selector or none.
    public struct Name: Hashable, Sendable {
        /// The module a `Module::` selector names, or empty.
        public var module: String
        public var chain: Census.Declaration.Path

        public init(module: String = "", chain: Census.Declaration.Path) {
            self.module = module
            self.chain = chain
        }
    }
}

extension Census.Reference.Name {
    /// The name a flat spelling holds: what precedes the first `::` is the module, and each dot a separator.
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
    /// `Module::A.B` or `A.B`, as a flat table holds it.
    public var description: String { (module.isEmpty ? "" : module + "::") + chain.description }
}
