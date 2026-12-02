extension Census.Member {
    /// What declares a member, by its keyword.
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case `func`
        case `init`
        case `var`
        case `let`
        case `subscript`
        case `case`
    }
}
