public import GitHub
public import Time

extension Census.Placement {
    /// Repositories of some owners, as GitHub listed them at one instant: where each is held, and, where a row states
    /// it, what the inventory states of it. A row that states nothing keeps what the inventory states. A complete
    /// listing is whole for each owner it names, so a repository deleted or moved leaves; one moved to another owner
    /// it names keeps what the inventory states of it.
    public struct Listing: Hashable, Sendable {
        /// The organizations and accounts listed, each in full.
        public let owners: [GitHub.Owner.Login]
        public let placements: [Census.Placement]
        /// When it was listed.
        public let at: Time.Instant
        /// Whether it lists every repository of its owners, private ones included. Only a complete listing removes
        /// from the inventory a repository of its owners that it does not list; a listing of the public repositories
        /// alone removes none.
        public let complete: Bool

        public init(owners: [GitHub.Owner.Login], placements: [Census.Placement], at: Time.Instant, complete: Bool = true) {
            self.owners = owners
            self.placements = placements
            self.at = at
            self.complete = complete
        }
    }
}
