extension Census.Dependency {
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case url
        case path
        case local
        case registry
    }
}
