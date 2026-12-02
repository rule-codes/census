extension Census {
    /// How far a declaration can be reached, as its modifier says. `open` is `public`: a subclass is not a fact here.
    ///
    /// A stand-in: swift-molecules/swift-lint has this enum as `Lint.Visibility`, in a target that imports SwiftSyntax,
    /// and its `declared(in:)` takes a setter's `private(set)` for the declaration's own level. Until the enum has a
    /// home a core can import, this is the census's.
    public enum Access: String, CaseIterable, Hashable, Sendable {
        case `public`
        case package
        case `internal`
        case `fileprivate`
        case `private`
    }
}
