extension Census.Check {
    /// What a check found: the build and tests passed, they failed, or the repository says it is not built this way;
    /// or that the sweep did not build it, or built it and did not run its tests. The last two say nothing of whether
    /// the head works.
    public enum State: String, CaseIterable, Hashable, Sendable {
        case green
        case red
        case excepted
        case notbuilt
        case notrun
    }
}

extension Census.Check.State: CustomStringConvertible {
    /// The word as a sweep's record and an address spell it.
    public var description: String { rawValue }
}

extension Census.Check.State {
    /// Whether a check in this state says whether the head works: green, red or excepted. A sweep that did not build
    /// or run a head says nothing of it.
    public var isVerdict: Bool {
        switch self {
        case .green, .red, .excepted: true
        case .notbuilt, .notrun: false
        }
    }
}
