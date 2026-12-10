import Version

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
        public var latest: String?

        public init(
            class: Census.Repository.Class? = nil,
            readme: String? = nil,
            platforms: [String] = [],
            embeddedTarget: String? = nil,
            upstream: String? = nil,
            matches: String? = nil,
            ci: String? = nil,
            role: String? = nil,
            latest: String? = nil
        ) {
            self.class = `class`
            self.readme = readme
            self.platforms = platforms
            self.embeddedTarget = embeddedTarget
            self.upstream = upstream
            self.matches = matches
            self.ci = ci
            self.role = role
            self.latest = latest
        }
    }
}

extension Census.Repository.Statement {
    public static func latest(of tags: [String]) -> String? {
        var newest: Version.Semantic?
        for tag in tags {
            let text = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            guard let version = Version.Semantic(parsing: text), version.prerelease.isEmpty, version.build.isEmpty else { continue }
            if newest.map({ $0 < version }) ?? true { newest = version }
        }
        return newest?.description
    }
}
