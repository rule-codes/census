extension Census.Worklist.Item {
    public enum Source: Hashable, Sendable {
        case rule(Census.Rule)
        case signal(Census.Signal)
    }
}

extension Census.Worklist.Item.Source: CustomStringConvertible {
    public var description: String {
        switch self {
        case .rule(let rule): rule.rawValue
        case .signal(let signal): signal.rawValue
        }
    }
}
