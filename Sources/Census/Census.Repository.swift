public import GitHub
public import Tagged

extension Census {
    public struct Repository: Hashable, Sendable {
        public let id: ID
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
    public typealias ID = Tagged<Census.Repository, String>
}
