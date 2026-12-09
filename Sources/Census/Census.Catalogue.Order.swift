extension Census.Catalogue {
    /// How entries within each class are ordered.
    public enum Order: Swift.String, Swift.CaseIterable, Swift.Hashable, Swift.Sendable {
        case name
        case used
        case depth
        case products
    }
}
