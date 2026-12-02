public import Tagged

extension Census.Graph {
    /// A library's root package, `source`, takes the library `target` with no trait condition.
    public struct Edge: Hashable, Sendable {
        public let source: Census.Revision.ID
        public let target: Census.Revision.ID

        public init(source: Census.Revision.ID, target: Census.Revision.ID) {
            self.source = source
            self.target = target
        }
    }
}
