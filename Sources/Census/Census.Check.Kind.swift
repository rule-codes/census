extension Census.Check {
    /// The kind of check a sweep makes: a build on a platform, and on Linux in a configuration; or one of the two gates
    /// that build nothing of their own, `allocations` (the counted allocations of the package's public calls hold) and
    /// `validate` (`package validate` passes).
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case linux
        case macos
        case windows
        case embedded
        case linuxRelease = "linux-release"
        case linuxDefault = "linux-default"
        case allocations
        case validate
        case hops
    }
}

extension Census.Check.Kind: CustomStringConvertible {
    /// The word as a sweep's record and an address spell it.
    public var description: String { rawValue }
}

extension Census.Check.Kind {
    /// Whether it is a build on a platform; the two gates and the hop count are none.
    public var isPlatform: Bool {
        switch self {
        case .linux, .macos, .windows, .embedded, .linuxRelease, .linuxDefault: true
        case .allocations, .validate, .hops: false
        }
    }
}
