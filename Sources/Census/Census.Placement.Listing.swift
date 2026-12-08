public import GitHub
public import Time

extension Census.Placement {
    /// Every repository of some owners, as GitHub listed them at one instant. A listing is whole for each owner it
    /// names: what it holds of an owner replaces every placement held of that owner, so a repository deleted or moved
    /// leaves.
    public struct Listing: Hashable, Sendable {
        /// The organizations and accounts listed, each in full.
        public let owners: [GitHub.Owner.Login]
        public let placements: [Census.Placement]
        /// When it was listed.
        public let at: Time.Instant

        public init(owners: [GitHub.Owner.Login], placements: [Census.Placement], at: Time.Instant) {
            self.owners = owners
            self.placements = placements
            self.at = at
        }
    }
}
