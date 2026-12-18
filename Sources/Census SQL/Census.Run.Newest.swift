#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Run {
        @Table("newestRuns")
        public struct Newest: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let run: Int?
        }
    }
#endif
