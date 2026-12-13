#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("known")
        public struct Known: SQL::SQL.Table, Equatable, Sendable {
            public let origin: String
            public let repository: String
            public let `class`: String
        }
    }
#endif
