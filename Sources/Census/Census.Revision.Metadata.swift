extension Census.Revision {
    /// What a revision's `.github/metadata.yaml` states of its repository. A revision without the file, or whose file
    /// states no class, states nothing.
    public struct Metadata: Hashable, Sendable {
        /// The class it states; none when it states none.
        public var `class`: Census.Repository.Class?
        /// Why its metadata could not be read, when it has the file and the file is not what it should be. Its class is
        /// then unknown: nothing is assumed of it, and no rule judges it.
        public var unread: String?

        public init(class: Census.Repository.Class? = nil, unread: String? = nil) {
            self.class = `class`
            self.unread = unread
        }
    }
}
