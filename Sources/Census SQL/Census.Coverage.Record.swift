#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Coverage {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("coverages")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let platform: String
            public let run: String
            public let at: Time.Instant
            public let state: String
            public let lines: Int
            public let executedLines: Int
            public let passed: Bool

            public init(_ coverage: Census.Coverage) {
                repository = coverage.repository.underlying.lowercased()
                head = coverage.head.rawValue
                platform = coverage.platform
                run = coverage.run
                at = coverage.at
                state = coverage.state.rawValue
                lines = Int(clamping: coverage.lines.total)
                executedLines = Int(clamping: coverage.lines.executed)
                passed = coverage.passed
            }
        }
    }

    extension Census.Coverage.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Coverage.Record {
        public static func later(than at: Time.Instant, of repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) && $0.at.gt(at) }
        }
    }
#endif
