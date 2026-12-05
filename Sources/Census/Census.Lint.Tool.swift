extension Census.Lint {
    /// A lint tool a sweep runs, by the name the sweep's record gives it.
    public enum Tool: String, CaseIterable, Hashable, Sendable {
        case swiftLinter = "swift-linter"
        case swiftFormat = "swift-format"
        case swiftlint
    }
}

extension Census.Lint.Tool: CustomStringConvertible {
    /// The word as a sweep's record and an address spell it.
    public var description: String { rawValue }
}
