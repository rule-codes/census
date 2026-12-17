extension Census.Lint {
    public enum Severity: String, CaseIterable, Hashable, Sendable {
        case error
        case warning
        case note
        case suppressed
    }
}

extension Census.Lint.Severity: CustomStringConvertible {
    public var description: String { rawValue }
}
