extension Census.Verdict {
    public enum Judgement: String, CaseIterable, Hashable, Sendable {
        case duplicate
        case different
    }
}

extension Census.Verdict.Judgement: CustomStringConvertible {
    public var description: String { rawValue }
}
