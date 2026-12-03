public import Package_Manager_Model
public import Tagged

extension Census.Package {
    /// A dependency a manifest declares on another package.
    public struct Dependency: Hashable, Sendable {
        public let package: Census.Package.ID
        public let identity: Package::Package.Dependency.Evaluation.Identity
        public let kind: Kind
        /// The URL, the directory or the registry identity it comes from, as the manifest spells it.
        public let location: String
        public let requirement: String
        /// The traits it asks for, by name.
        public let traits: [String]

        public init(
            package: Census.Package.ID,
            identity: Package::Package.Dependency.Evaluation.Identity,
            kind: Kind = .url,
            location: String,
            requirement: String = "branch main",
            traits: [String] = ["default"]
        ) {
            self.package = package
            self.identity = identity
            self.kind = kind
            self.location = location
            self.requirement = requirement
            self.traits = traits
        }
    }
}
