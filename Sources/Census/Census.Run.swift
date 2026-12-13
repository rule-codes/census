public import Tagged
public import Time

extension Census {
    public struct Run: Hashable, Sendable {
        public let id: ID
        public let name: String
        public let at: Time.Instant

        public init(id: ID, name: String, at: Time.Instant) {
            self.id = id
            self.name = name
            self.at = at
        }
    }
}

extension Census.Run {
    public typealias ID = Tagged<Census.Run, Int>
}
