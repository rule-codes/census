#if SQL
    public import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Time

    extension Census.Declaration {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("layouts")
        public struct Layout: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let package: String
            public let path: String
            public let requirements: String
            public let layout: String
            public let isFrozen: Bool
            public let head: String
            public let heads: Int
            public let since: Time.Instant

            public init(
                repository: String,
                package: String,
                path: String,
                requirements: String,
                layout: String,
                isFrozen: Bool,
                head: String,
                heads: Cardinal,
                since: Time.Instant
            ) {
                self.repository = repository
                self.package = package
                self.path = path
                self.requirements = requirements
                self.layout = layout
                self.isFrozen = isFrozen
                self.head = head
                self.heads = Int(clamping: heads)
                self.since = since
            }
        }
    }

    extension Census.Declaration.Layout {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }
#endif
