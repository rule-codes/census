public import Package
public import Tagged

extension Census.Reference {
    /// The target that declares a type, and the package that target is of.
    public struct Declaring: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name

        public init(package: Census.Package.ID, target: Package::Package.Target.Name) {
            self.package = package
            self.target = target
        }
    }
}
