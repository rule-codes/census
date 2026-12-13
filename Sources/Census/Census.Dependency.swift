public import Package_Manager_Model
public import Tagged

extension Census {
    public struct Dependency: Hashable, Sendable {
        public let package: Census.Package.ID
        public let identity: Package::Package.Dependency.Evaluation.Identity
        public let kind: Kind
        public let location: String
        public let requirement: String
        public let traits: [String]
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
