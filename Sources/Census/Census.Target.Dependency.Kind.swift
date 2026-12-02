extension Census.Target.Dependency {
    /// What a target depends on: a target of its own package, or a product.
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case target
        case product
    }
}
