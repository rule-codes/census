extension Census.Repository.Statement {
    public enum Field: String, CaseIterable, Hashable, Sendable {
        case `class`
        case readme
        case platforms
        case embeddedTarget = "embedded-target"
        case upstream
        case matches
        case ci
        case role
        case latest
        case organization
        case platform
        case proof
        case differences
        case tagged
        case exceptions
    }
}
