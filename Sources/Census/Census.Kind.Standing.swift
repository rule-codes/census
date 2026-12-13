extension Census.Kind {
    public enum Standing: String, CaseIterable, Hashable, Sendable {
        case fold
        case cycle
        case `class`
    }
}
