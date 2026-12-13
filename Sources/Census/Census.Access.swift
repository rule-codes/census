extension Census {
    public enum Access: String, CaseIterable, Hashable, Sendable {
        case `public`
        case package
        case `internal`
        case `fileprivate`
        case `private`
    }
}
