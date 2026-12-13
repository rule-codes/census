extension Census.Declaration {
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case `struct`
        case `enum`
        case `class`
        case actor
        case `protocol`
        case `typealias`
        case macro
    }
}
