public import GitHub
public import Time

extension Census.Placement {
    public struct Listing: Hashable, Sendable {
        public let owners: [GitHub.Owner.Login]
        public let placements: [Census.Placement]
        public let at: Time.Instant
        public let complete: Bool
        public let gone: [GitHub.Owner.Login]

        public init(
            owners: [GitHub.Owner.Login],
            placements: [Census.Placement],
            at: Time.Instant,
            complete: Bool = true,
            gone: [GitHub.Owner.Login] = []
        ) {
            self.owners = owners
            self.placements = placements
            self.at = at
            self.complete = complete
            self.gone = gone
        }
    }
}
