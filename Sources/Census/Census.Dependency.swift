public import Package_Manager_Model
public import Tagged

extension Census {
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
        /// The traits of the declaring package under which it asks for one of its traits: what `.when(traits:)` names.
        public let conditions: [String]

        public init(
            package: Census.Package.ID,
            identity: Package::Package.Dependency.Evaluation.Identity,
            kind: Kind = .url,
            location: String,
            requirement: String = "branch main",
            traits: [String] = ["default"],
            conditions: [String] = []
        ) {
            self.package = package
            self.identity = identity
            self.kind = kind
            self.location = location
            self.requirement = requirement
            self.traits = traits
            self.conditions = conditions
        }
    }
}
