public import Git
public import Time

extension Census {
    /// What one check of a sweep said of one repository at one commit: whether its build and tests passed on one kind
    /// of build. A check is kept per repository, commit and kind; it outlives the runs and revisions of the census.
    public struct Check: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let commit: Git.Object.ID
        public let kind: Kind
        public let state: State
        /// What the sweep said about it, such as `its tests pass`.
        public let detail: String
        /// The address of the workflow run that checked it.
        public let run: String
        /// When the sweep that checked it finished.
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            commit: Git.Object.ID,
            kind: Kind,
            state: State,
            detail: String,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.commit = commit
            self.kind = kind
            self.state = state
            self.detail = detail
            self.run = run
            self.at = at
        }
    }
}
