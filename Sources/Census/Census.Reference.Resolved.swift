public import Cardinal
public import Package
public import Tagged

extension Census.Reference {
    /// A written reference resolved to a declared type, lexically, against the types of the target and of every
    /// target it reaches through its dependencies. It depends on other repositories' commits, so it belongs to a run
    /// and is no fact of a revision.
    public struct Resolved: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let from: Census.Declaration.Path
        public let position: Census.Reference.Position
        /// The declared type it resolves to.
        public let type: Census.Declaration.Path
        /// The target that declares that type, and its package.
        public let declaring: Declaring
        /// Whether more than one target it sees declares a type it could name.
        public let isAmbiguous: Bool
        public var count: Cardinal

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            from: Census.Declaration.Path = [],
            position: Census.Reference.Position = .body,
            type: Census.Declaration.Path,
            declaring: Declaring,
            isAmbiguous: Bool = false,
            count: Cardinal = 1
        ) {
            self.package = package
            self.target = target
            self.from = from
            self.position = position
            self.type = type
            self.declaring = declaring
            self.isAmbiguous = isAmbiguous
            self.count = count
        }
    }
}
