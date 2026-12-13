#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Unused {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("unused")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let platform: String
            public let run: String
            public let at: Time.Instant
            public let dependents: String

            public init(_ unused: Census.Unused) {
                repository = unused.repository.underlying.lowercased()
                head = unused.head.rawValue
                platform = unused.platform
                run = unused.run
                at = unused.at
                dependents = unused.dependents.joined(separator: "\n")
            }
        }
    }

    extension Census.Unused.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Unused.Record {
        public static func later(than at: Time.Instant, of repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) && $0.at.gt(at) }
        }
    }
#endif
