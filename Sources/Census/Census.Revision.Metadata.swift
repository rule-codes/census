public import GitHub_Standard
public import Tagged

extension Census.Revision {
    /// What a revision's `.github/metadata.yaml` states of its repository. A revision without the file, or whose file
    /// holds neither key, states nothing.
    public struct Metadata: Hashable, Sendable {
        /// The layer it states. A repository states its own, and an organization's `.github` repository states the
        /// one of every repository of the organization that states none.
        public var layer: Census.Layer?
        /// The class it states; none when it states none.
        public var `class`: Census.Repository.Class?
        /// The organizations it states it governs, in the order it states them. Only the control organization's own
        /// `.github` repository speaks so: the list any other repository states is recorded and decides nothing.
        public var governs: [GitHub.Owner.Login]
        /// Why its metadata could not be read, when it has the file and the file is not what it should be. Its class is
        /// then unknown: nothing is assumed of it, and no rule judges it.
        public var unread: String?

        public init(
            layer: Census.Layer? = nil,
            class: Census.Repository.Class? = nil,
            governs: [GitHub.Owner.Login] = [],
            unread: String? = nil
        ) {
            self.layer = layer
            self.class = `class`
            self.governs = governs
            self.unread = unread
        }
    }
}
