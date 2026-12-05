extension Census.Check {
    /// The kind of build a sweep checks: the platform it builds on, and on Linux the configuration it builds in.
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        case linux
        case macos
        case windows
        case embedded
        case linuxRelease = "linux-release"
        case linuxDefault = "linux-default"
    }
}

extension Census.Check.Kind: CustomStringConvertible {
    /// The word as a sweep's record and an address spell it.
    public var description: String { rawValue }
}
