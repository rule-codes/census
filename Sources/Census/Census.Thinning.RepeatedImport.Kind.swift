extension Census.Thinning.RepeatedImport {
    /// Whether a repeatedly imported low-level module is a system/platform framework or a low-depth library.
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case framework
        case library = "low-depth library"
    }
}

extension Census.Thinning.RepeatedImport.Kind: CustomStringConvertible {
    public var description: String { rawValue }
}
