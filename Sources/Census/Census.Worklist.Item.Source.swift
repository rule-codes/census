extension Census.Worklist.Item {
    /// Where an item comes from: a fleet rule over a run, or what the sweeps' results say.
    public enum Source: Hashable, Sendable {
        case rule(Census.Rule)
        case signal(Census.Signal)
    }
}

extension Census.Worklist.Item.Source: CustomStringConvertible {
    /// The rule's or the signal's word.
    public var description: String {
        switch self {
        case .rule(let rule): rule.rawValue
        case .signal(let signal): signal.rawValue
        }
    }
}
