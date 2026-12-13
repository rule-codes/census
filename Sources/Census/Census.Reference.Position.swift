extension Census.Reference {
    public enum Position: String, CaseIterable, Comparable, Hashable, Sendable {
        case stored
        case parameter
        case `return`
        case inheritance
        case `extension`
        case constraint
        case alias
        case genericArgument = "generic_argument"
        case `case`
        case body
        case other
    }
}

extension Census.Reference.Position {
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}
