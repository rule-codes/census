#if SQL
    public import Census
    import Git
    import GitHub
    import Package
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Revision {
        @Table("repositoryRevisions")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let id: Int
            public let repository: String
            public let `class`: String?
            public let description: String?
            public let concept: String
            public let head: String
            public let reader: Int
            public let dirty: Bool

            public init(_ facts: Census.Revision.Facts, id: Census.Revision.ID) {
                let revision = facts.revision
                self.id = id.underlying
                repository = revision.repository.id.underlying
                `class` = facts.class?.rawValue
                description = facts.description
                concept = Package::Package.Concept(revision.repository.id).text
                head = revision.commit.rawValue
                reader = Census.Revision.Facts.version.underlying
                dirty = revision.dirty
            }
        }
    }
#endif
