public import Package
public import Tagged

extension Census {
    public struct Requirement: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let kind: Kind
        public let name: String
        public let provider: Package::Package.Name?
        public let platforms: [String]
        public let traits: [String]

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            kind: Kind = .product,
            name: String,
            provider: Package::Package.Name? = nil,
            platforms: [String] = [],
            traits: [String] = []
        ) {
            self.package = package
            self.target = target
            self.kind = kind
            self.name = name
            self.provider = provider
            self.platforms = platforms
            self.traits = traits
        }
    }
}
