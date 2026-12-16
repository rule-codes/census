extension Census.Repository.Statement {
    public struct Change: Hashable, Sendable {
        public var values: Census.Repository.Statement
        public var named: Set<Field>

        public init(_ values: Census.Repository.Statement, naming named: Set<Field> = Set(Field.allCases)) {
            self.values = values
            self.named = named
        }
    }
}

extension Census.Repository.Statement {
    public init(_ held: Census.Repository.Statement, changing change: Change) {
        var stated = held
        let values = change.values
        for field in change.named {
            switch field {
            case .class: stated.class = values.class
            case .readme: stated.readme = values.readme
            case .platforms: stated.platforms = values.platforms
            case .embeddedTarget: stated.embeddedTarget = values.embeddedTarget
            case .upstream: stated.upstream = values.upstream
            case .matches: stated.matches = values.matches
            case .ci: stated.ci = values.ci
            case .role: stated.role = values.role
            case .latest: stated.latest = values.latest
            case .organization: stated.organization = values.organization
            case .platform: stated.platform = values.platform
            case .proof: stated.proof = values.proof
            case .differences: stated.differences = values.differences
            case .tagged: stated.tagged = values.tagged
            case .exceptions: stated.exceptions = values.exceptions
            }
        }
        self = stated
    }
}
