public import Package

extension Census.Traits {
    public struct Requirement: Hashable, Sendable {
        public let product: String
        public let target: Package::Package.Target.Name
        public let traits: [String]
        public let isNamed: Bool

        public init(product: String, target: Package::Package.Target.Name, traits: [String], isNamed: Bool) {
            self.product = product
            self.target = target
            self.traits = traits
            self.isNamed = isNamed
        }
    }
}
