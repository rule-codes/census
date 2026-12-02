public import Tagged

extension Census.Graph {
    /// A placed library: its revision, its root package, and the layer it is placed in.
    public struct Node: Hashable, Sendable {
        public let revision: Census.Revision.ID
        public let package: Census.Package.ID
        public let layer: Census.Layer

        public init(revision: Census.Revision.ID, package: Census.Package.ID, layer: Census.Layer) {
            self.revision = revision
            self.package = package
            self.layer = layer
        }
    }
}
