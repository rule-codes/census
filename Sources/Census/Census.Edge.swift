public import Tagged

extension Census {
    /// A library's root package, `source`, takes the library `target`: with no trait condition, or, when `gated`,
    /// only behind one.
    public struct Edge: Hashable, Sendable {
        public let source: Census.Revision.ID
        public let target: Census.Revision.ID
        /// Whether every target dependency that makes the edge names a trait condition.
        public let gated: Bool

        public init(source: Census.Revision.ID, target: Census.Revision.ID, gated: Bool = false) {
            self.source = source
            self.target = target
            self.gated = gated
        }
    }
}
