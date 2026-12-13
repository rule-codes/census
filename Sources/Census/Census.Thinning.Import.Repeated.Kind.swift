extension Census.Thinning.Import.Repeated {
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case framework
        case library = "low-depth library"
    }
}

extension Census.Thinning.Import.Repeated.Kind: CustomStringConvertible {
    public var description: String { rawValue }
}
