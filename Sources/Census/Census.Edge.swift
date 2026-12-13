public import Tagged

extension Census {
    public struct Edge: Hashable, Sendable {
        public let source: Census.Revision.ID
        public let target: Census.Revision.ID
        public let gated: Bool

        public init(source: Census.Revision.ID, target: Census.Revision.ID, gated: Bool = false) {
            self.source = source
            self.target = target
            self.gated = gated
        }
    }
}
