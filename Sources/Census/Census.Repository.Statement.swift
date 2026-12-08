extension Census.Repository {
    /// What census's inventory holds of a repository beside where it is held: its class, the family its README is
    /// written in, the platforms it builds for, its Embedded target, and, for a fork, its upstream and the version it
    /// matches, and how its CI runs. The inventory is the only place these are kept: a repository holds no file that
    /// states them. Each is none, or empty, when nothing is stated.
    public struct Statement: Hashable, Sendable {
        /// What kind of repository it is.
        public var `class`: Census.Repository.Class?
        /// The family of its README, a letter such as `E`, which the README check reads.
        public var readme: String?
        /// The platforms it builds for, such as `apple` and `linux`; empty is every platform.
        public var platforms: [String]
        /// The target the Embedded sweep builds; none when it builds none of its own.
        public var embeddedTarget: String?
        /// A fork's upstream, as its URL.
        public var upstream: String?
        /// The upstream version a fork's API matches.
        public var matches: String?
        /// How its CI runs when not as the fleet's: `per-issue` for a repository of reproducers its own workflow runs
        /// one by one.
        public var ci: String?

        public init(
            class: Census.Repository.Class? = nil,
            readme: String? = nil,
            platforms: [String] = [],
            embeddedTarget: String? = nil,
            upstream: String? = nil,
            matches: String? = nil,
            ci: String? = nil
        ) {
            self.class = `class`
            self.readme = readme
            self.platforms = platforms
            self.embeddedTarget = embeddedTarget
            self.upstream = upstream
            self.matches = matches
            self.ci = ci
        }
    }
}
