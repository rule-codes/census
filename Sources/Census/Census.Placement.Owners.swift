public import GitHub

extension Census.Placement {
    /// Whose every repository census places: organizations and personal accounts, which GitHub lists apart. The list
    /// is the control organization's: its `.github` repository's `.github/metadata.yaml` states it under `places:`,
    /// and census holds none of its own.
    public struct Owners: Hashable, Sendable {
        public let organizations: [GitHub.Owner.Login]
        public let accounts: [GitHub.Owner.Login]

        public init(organizations: [GitHub.Owner.Login], accounts: [GitHub.Owner.Login]) {
            self.organizations = organizations
            self.accounts = accounts
        }
    }
}
