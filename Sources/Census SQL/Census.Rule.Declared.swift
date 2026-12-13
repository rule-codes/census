#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("declared")
        public struct Declared: SQL::SQL.Table, Equatable, Sendable {
            public let package: String
            public let path: String
            public let requirements: String
            public let claimed: Int
        }
    }
#endif
