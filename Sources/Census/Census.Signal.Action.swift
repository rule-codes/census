extension Census.Signal {
    /// What is done about a signal.
    public enum Action: String, CaseIterable, Hashable, Sendable {
        case repair = "make it build and its tests pass, starting from the first error"
        case end = "make its tests end in their time: find the test that hangs or waits"
        case quicken = "make its tests take at most ten seconds: split, speed up or move out the slow ones"
        case recover = "find what made its tests slower since the days before"
        case steady = "make the test that fails now and then fail always or never"
    }
}

extension Census.Signal.Action {
    /// What is done about `signal`.
    public init(_ signal: Census.Signal) {
        switch signal {
        case .red: self = .repair
        case .timeout: self = .end
        case .budget: self = .quicken
        case .slowdown: self = .recover
        case .occasional: self = .steady
        }
    }
}

extension Census.Signal.Action: CustomStringConvertible {
    /// What is done, in words.
    public var description: String { rawValue }
}
