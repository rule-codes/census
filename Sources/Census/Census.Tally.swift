public import Cardinal

extension Census {
    /// How many rows of each kind a store holds, over every revision.
    public struct Tally: Hashable, Sendable {
        public let revisions: Cardinal
        public let packages: Cardinal
        public let dependencies: Cardinal
        public let products: Cardinal
        public let targets: Cardinal
        public let declarations: Cardinal
        public let traits: Cardinal
        public let targetDependencies: Cardinal
        public let imports: Cardinal
        public let failures: Cardinal

        public init(
            revisions: Cardinal = 0,
            packages: Cardinal = 0,
            dependencies: Cardinal = 0,
            products: Cardinal = 0,
            targets: Cardinal = 0,
            declarations: Cardinal = 0,
            traits: Cardinal = 0,
            targetDependencies: Cardinal = 0,
            imports: Cardinal = 0,
            failures: Cardinal = 0
        ) {
            self.revisions = revisions
            self.packages = packages
            self.dependencies = dependencies
            self.products = products
            self.targets = targets
            self.declarations = declarations
            self.traits = traits
            self.targetDependencies = targetDependencies
            self.imports = imports
            self.failures = failures
        }
    }
}
