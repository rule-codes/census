#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("parallel")
        public struct Parallel: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let package: String
            public let path: String
            public let requirements: String
        }
    }
#endif
