extension Census.Traits {
    public struct Located: Hashable, Sendable {
        public let dependency: Census.Dependency
        public let from: Census.Package.ID?
        public let within: Census.Package.ID?
        public let isBuilt: Bool

        public init(_ dependency: Census.Dependency, from: Census.Package.ID?, within: Census.Package.ID? = nil, isBuilt: Bool = false) {
            self.dependency = dependency
            self.from = from
            self.within = within
            self.isBuilt = isBuilt
        }
    }
}
