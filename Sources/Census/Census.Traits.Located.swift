extension Census.Traits {
    /// A dependency with the root package it comes from.
    public struct Located: Hashable, Sendable {
        public let dependency: Census.Dependency
        public let from: Census.Package.ID?

        public init(_ dependency: Census.Dependency, from: Census.Package.ID?) {
            self.dependency = dependency
            self.from = from
        }
    }
}
