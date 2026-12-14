extension Census.Burden {
    public struct Dependency: Hashable, Sendable {
        public let name: Swift.String
        public let targets: [Swift.String]
        public let products: [Swift.String]
        public let traits: [Swift.String]

        public init(name: Swift.String, targets: [Swift.String], products: [Swift.String], traits: [Swift.String]) {
            self.name = name
            self.targets = targets
            self.products = products
            self.traits = traits
        }
    }
}
