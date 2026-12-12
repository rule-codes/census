public import Git
public import Tagged
public import Time

extension Census.Check {
    public struct Request: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let kind: Kind
        public let at: Time.Instant

        public init(repository: Census.Repository.ID, head: Git.Object.ID, kind: Kind, at: Time.Instant) {
            self.repository = repository
            self.head = head
            self.kind = kind
            self.at = at
        }
    }
}
