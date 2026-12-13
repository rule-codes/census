#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("downstreamDeclared")
        public struct Downstream: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let package: String
            public let path: String
            public let requirements: String
            public let enclosing: String
        }
    }
#endif
