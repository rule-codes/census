#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("counted")
        public struct Counted: SQL::SQL.Table, Equatable, Sendable {
            public let path: String
            public let requirements: String
            public let packages: Int
            public let claimants: Int
        }
    }
#endif
