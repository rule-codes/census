#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Time

    extension Census.Lint {
        @Table("latestLint")
        public struct Latest: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let tool: String
            public let at: Time.Instant?
        }
    }
#endif
