extension Census.Coverage.Function {
    @frozen public enum State: String, CaseIterable, Hashable, Sendable {
        case executed
        case never = "never executed"
        case absent
    }
}

extension Census.Coverage.Function.State: CustomStringConvertible {
    public var description: String { rawValue }
}
