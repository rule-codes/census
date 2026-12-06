extension Census.Traits {
    /// What one manifest asks of one dependency, and what it has to.
    public struct Derived: Hashable, Sendable {
        public let package: Census.Package.ID
        public let dependency: Census.Dependency
        public let from: Census.Package.ID
        /// The traits it asks for, by name.
        public let named: [String]
        /// For each product it takes whose target is wholly behind traits, those traits: it has to name one of each.
        public let required: [Requirement]
        /// The traits it names that change nothing it takes and that no package below it asks of the same
        /// dependency.
        public let unneeded: [String]

        public init(
            package: Census.Package.ID,
            dependency: Census.Dependency,
            from: Census.Package.ID,
            named: [String],
            required: [Requirement],
            unneeded: [String]
        ) {
            self.package = package
            self.dependency = dependency
            self.from = from
            self.named = named
            self.required = required
            self.unneeded = unneeded
        }
    }
}
