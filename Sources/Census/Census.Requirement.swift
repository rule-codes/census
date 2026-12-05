public import Package
public import Tagged

extension Census {
    /// A dependency a target declares: on a target of its package, or on a product.
    public struct Requirement: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let kind: Kind
        public let name: String
        /// The package a product comes from, as the manifest names it; none for a target or a name alone.
        public let provider: Package::Package.Name?
        /// The platforms it is limited to; none when it holds on every platform.
        public let platforms: [String]
        /// The package's traits of which one must be on; none when it names no trait.
        public let traits: [String]

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            kind: Kind = .product,
            name: String,
            provider: Package::Package.Name? = nil,
            platforms: [String] = [],
            traits: [String] = []
        ) {
            self.package = package
            self.target = target
            self.kind = kind
            self.name = name
            self.provider = provider
            self.platforms = platforms
            self.traits = traits
        }
    }
}
