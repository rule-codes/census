public import Package
public import Tagged

extension Census.Revision.Facts {
    /// A target of a package, as ``exposed`` names one.
    public struct Exposed: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Target.Name

        public init(package: Census.Package.ID, target: Package::Target.Name) {
            self.package = package
            self.target = target
        }
    }
}
