public import Package
public import Package_Manager_Model
public import Tagged

extension Census {
    /// A product a manifest vends.
    public struct Product: Hashable, Sendable {
        public let package: Census.Package.ID
        public let name: Package::Package.Product.Name
        /// A library, with how it is linked, an executable or a plugin.
        public let kind: Package::Package.Manifest.Product.Kind
        public let targets: [Package::Package.Target.Name]

        public init(
            package: Census.Package.ID,
            name: Package::Package.Product.Name,
            kind: Package::Package.Manifest.Product.Kind = .library(.automatic),
            targets: [Package::Package.Target.Name]
        ) {
            self.package = package
            self.name = name
            self.kind = kind
            self.targets = targets
        }
    }
}
