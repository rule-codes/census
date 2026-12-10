extension Census.Verdict {
    public enum Report: String, CaseIterable, Hashable, Sendable {
        case namesake
        case shape
    }
}

extension Census.Verdict.Report: CustomStringConvertible {
    public var description: String { rawValue }
}
