#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("spread")
        public struct Spread: SQL::SQL.Table, Equatable, Sendable {
            public let path: String
            public let requirements: String
            public let repositories: Int
        }
    }
#endif
