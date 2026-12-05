extension Census.Check {
    /// What a check found: the build and tests passed, they failed, or the repository says it is not built this way.
    public enum State: String, CaseIterable, Hashable, Sendable {
        case green
        case red
        case excepted
    }
}

extension Census.Check.State: CustomStringConvertible {
    /// The word as a sweep's record and an address spell it.
    public var description: String { rawValue }
}
