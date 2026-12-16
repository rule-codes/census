extension Census.Lint {
    public enum Tool: String, CaseIterable, Hashable, Sendable {
        case swiftLinter = "swift-linter"
        case swiftFormat = "swift-format"
        case swiftlint
    }
}

extension Census.Lint.Tool: CustomStringConvertible {
    public var description: String { rawValue }
}

extension Census.Lint.Tool: LosslessStringConvertible {
    public init?(_ description: String) {
        self.init(rawValue: description)
    }
}
