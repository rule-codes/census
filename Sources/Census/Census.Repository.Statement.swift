extension Census.Repository {
    public struct Statement: Hashable, Sendable {
        public var `class`: Census.Repository.Class?
        public var readme: String?
        public var platforms: [String]
        public var embeddedTarget: String?
        public var upstream: String?
        public var matches: String?
        public var ci: String?
        public var role: String?

        public init(
            class: Census.Repository.Class? = nil,
            readme: String? = nil,
            platforms: [String] = [],
            embeddedTarget: String? = nil,
            upstream: String? = nil,
            matches: String? = nil,
            ci: String? = nil,
            role: String? = nil
        ) {
            self.class = `class`
            self.readme = readme
            self.platforms = platforms
            self.embeddedTarget = embeddedTarget
            self.upstream = upstream
            self.matches = matches
            self.ci = ci
            self.role = role
        }
    }
}
