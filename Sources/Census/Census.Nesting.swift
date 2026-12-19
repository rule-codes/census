public import Tagged

extension Census {
    public struct Nesting: Hashable, Sendable {
        public let revision: Census.Revision.ID
        public let package: Census.Package.ID
        public let path: Census.Declaration.Path
        public let holder: Census.Revision.ID

        public init(revision: Census.Revision.ID, package: Census.Package.ID, path: Census.Declaration.Path, holder: Census.Revision.ID) {
            self.revision = revision
            self.package = package
            self.path = path
            self.holder = holder
        }
    }
}
