extension Census.Package.Dependency {
    /// Where a manifest says a dependency comes from.
    ///
    /// A stand-in: swift-standards/swift-spm-standard has `Package.Dependency.Source.Kind` (`path`, `url`, `registry`)
    /// as an internal type of its coder, and tells a local repository from a remote one only inside
    /// `Package.Dependency.Evaluation.Source`. When that kind is public and has the fourth case, this is it.
    public enum Kind: String, CaseIterable, Hashable, Sendable {
        /// A repository at a URL.
        case url
        /// A directory, taken as it is.
        case path
        /// A repository in a directory of this machine.
        case local
        case registry
    }
}
