public import Tagged

extension Census {
    public struct Burden: Hashable, Sendable {
        public let package: Census.Package.ID
        public let dependencies: [Dependency]
        public let users: [User]

        public init(package: Census.Package.ID, dependencies: [Dependency], users: [User]) {
            self.package = package
            self.dependencies = dependencies
            self.users = users
        }
    }
}

extension Census.Burden {
    public var resolved: Swift.Int { users.reduce(0) { $0 + $1.resolved.count } }
}

extension Census.Traits {
    public var burdens: [Census.Burden] { Census.Burden.Graph(self).burdens(of: nil) }

    public func burden(of package: Census.Package.ID) -> Census.Burden? {
        Census.Burden.Graph(self).burdens(of: package).first
    }
}
