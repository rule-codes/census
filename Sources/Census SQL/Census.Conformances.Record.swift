#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Conformances {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("conformances")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let platform: String
            public let run: String
            public let at: Time.Instant
            public let state: String
            public let types: Int

            public init(_ conformances: Census.Conformances) {
                repository = conformances.repository.underlying.lowercased()
                head = conformances.head.rawValue
                platform = conformances.platform
                run = conformances.run
                at = conformances.at
                state = conformances.state.rawValue
                types = Int(clamping: conformances.types)
            }
        }
    }

    extension Census.Conformances.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Conformances.Record {
        public static func later(than at: Time.Instant, of repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) && $0.at.gt(at) }
        }
    }
#endif
