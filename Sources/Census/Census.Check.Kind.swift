extension Census.Check {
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
        case interface
        case coverage
        case conformances
        case settings
        case ios
        case tvos
        case watchos
        case visionos
    }
}

extension Census.Check.Kind: CustomStringConvertible {
    public var description: String { rawValue }
}

extension Census.Check.Kind {
    public var isPlatform: Bool {
        switch self {
        case .linux, .macos, .windows, .embedded, .linuxRelease, .linuxDefault, .ios, .tvos, .watchos, .visionos: true
        case .allocations, .validate, .hops, .interface, .coverage, .conformances, .settings: false
        }
    }

    public var isGate: Bool {
        switch self {
        case .linux, .macos, .windows, .embedded, .linuxRelease, .linuxDefault, .allocations, .validate: true
        case .hops, .interface, .coverage, .conformances, .settings, .ios, .tvos, .watchos, .visionos: false
        }
    }
}
