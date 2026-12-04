#if SQL
    public import Census
    public import Cardinal
    public import GitHub
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Revision {
        /// An organization a revision's metadata states it governs, at its place in the list.
        @Table("governed")
        public struct Governed: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let place: Int
            public let organization: String

            public init(_ organization: GitHub.Owner.Login, at place: Cardinal, revision: Census.Revision.ID) {
                self.revision = revision.underlying
                self.place = Int(clamping: place)
                self.organization = organization.underlying
            }
        }
    }
#endif
