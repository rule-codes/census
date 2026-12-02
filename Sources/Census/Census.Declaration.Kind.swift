extension Census.Declaration {
    /// What declares a type, by its keyword. A macro is no type, and is declared at a path as one is: a package
    /// whose name claims that path owns it.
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
