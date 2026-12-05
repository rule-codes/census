extension Census.Lint {
    /// How a lint tool ranks a finding. A note is counted apart from a tool's findings.
    public enum Severity: String, CaseIterable, Hashable, Sendable {
        case error
        case warning
        case note
    }
}

extension Census.Lint.Severity: CustomStringConvertible {
    /// The word as a sweep's record and an address spell it.
    public var description: String { rawValue }
}
