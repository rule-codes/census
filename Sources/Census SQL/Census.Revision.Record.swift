#if SQL
    public import Census
    import Git
    import GitHub
    import Package
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Revision {
        /// A revision's row. Every fact row names one by its `id`.
        @Table("repositoryRevisions")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let id: Int
            public let repository: String
            /// The layer the revision states for its organization; none when it states none.
            public let layer: String?
            /// The class the revision states, and the destination it states with `pre-institute`.
            public let `class`: String?
            public let destination: String?
            /// Why its metadata could not be read; none when it was read or it has none.
            public let unread: String?
            /// The one line GitHub shows of the repository; none when it has none.
            public let description: String?
            public let concept: String
            public let head: String
            /// The version of the reader that read it, ``Census/Revision/Facts/version``: a clean revision read by
            /// another version is another revision, and is read again.
            public let reader: Int
            public let dirty: Bool

            public init(_ facts: Census.Revision.Facts, id: Census.Revision.ID) {
                let revision = facts.revision
                self.id = id.underlying
                repository = revision.repository.id.underlying
                layer = facts.metadata.layer?.rawValue
                `class` =
                    if let stated = facts.metadata.class {
                        Census.Repository.Word(stated).rawValue
                    } else {
                        nil
                    }
                destination = facts.metadata.class?.destination?.underlying
                unread = facts.metadata.unread
                description = facts.description
                concept = Package::Package.Concept(revision.repository.id).text
                head = revision.commit.rawValue
                reader = Census.Revision.Facts.version.underlying
                dirty = revision.dirty
            }
        }
    }
#endif
