extension Census.Kind {
    /// Why a kind is a package of its own, or that it need not be one.
    public enum Standing: String, CaseIterable, Hashable, Sendable {
        /// It can be a part of its parent, once the kinds that fold in earlier rounds have; `kind package` finds it.
        case fold
        /// Another of its dependencies reaches its parent, so its parent cannot take that dependency.
        case cycle
        /// Another of its dependencies is in a layer above its parent's, and none reaches its parent.
        case layer
    }
}
