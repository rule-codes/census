public import Package

extension Census.Traits {
    /// A product a manifest takes, its target that is wholly behind traits, and those traits.
    public struct Requirement: Hashable, Sendable {
        public let product: String
        public let target: Package::Package.Target.Name
        public let traits: [String]
        /// Whether the manifest asks for one of them, directly or through a trait that enables it.
        public let isNamed: Bool

        public init(product: String, target: Package::Package.Target.Name, traits: [String], isNamed: Bool) {
            self.product = product
            self.target = target
            self.traits = traits
            self.isNamed = isNamed
        }
    }
}
