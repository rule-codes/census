public import GitHub_Standard
public import Tagged

extension Census {
    /// A repository of the fleet, as the inventory found it.
    public struct Repository: Hashable, Sendable {
        public let id: ID
        /// Where it is published, when it has an origin.
        public let origin: GitHub.Repository.Slug?
        public let organization: GitHub.Owner.Login

        public init(id: ID, origin: GitHub.Repository.Slug?, organization: GitHub.Owner.Login) {
            self.id = id
            self.origin = origin
            self.organization = organization
        }
    }
}

extension Census.Repository {
    /// A repository's path under the root the inventory walked, such as `swift-atoms/swift-alpha` or `rule-codes/alpha`.
    public typealias ID = Tagged<Census.Repository, String>
}
