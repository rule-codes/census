public import Git
public import Time

extension Census {
    /// What one check of a sweep said of one repository at one head: whether its build and tests passed on one kind of
    /// build. A check is kept per repository, head and kind; it outlives the runs and revisions of the census.
    public struct Check: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let head: Git.Object.ID
        public let kind: Kind
        public let state: State
        /// When its present state began: the time the first sweep that found this state for this head finished.
        public let since: Time.Instant
        /// What the sweep said about it, such as `its tests pass`.
        public let detail: String
        /// The address of the workflow run that checked it.
        public let run: String
        /// When the sweep that checked it finished.
        public let at: Time.Instant

        public init(
            repository: Census.Repository.ID,
            head: Git.Object.ID,
            kind: Kind,
            state: State,
            since: Time.Instant? = nil,
            detail: String,
            run: String,
            at: Time.Instant
        ) {
            self.repository = repository
            self.head = head
            self.kind = kind
            self.state = state
            self.since = since ?? at
            self.detail = detail
            self.run = run
            self.at = at
        }
    }
}
