public import Package
public import Tagged

extension Census.Revision {
    /// A target of a package, as ``exposed`` names one.
    public struct Exposed: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name

        public init(package: Census.Package.ID, target: Package::Package.Target.Name) {
            self.package = package
            self.target = target
        }
    }
}
