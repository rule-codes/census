public import Tagged

extension Census {
    /// A placed library: its revision, its root package, and the class its repository states.
    public struct Node: Hashable, Sendable {
        public let revision: Census.Revision.ID
        public let package: Census.Package.ID
        public let `class`: Census.Repository.Class

        public init(revision: Census.Revision.ID, package: Census.Package.ID, class: Census.Repository.Class) {
            self.revision = revision
            self.package = package
            self.class = `class`
        }
    }
}
