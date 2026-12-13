#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("edges")
        public struct Edge: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let from: String?
            public let origin: String?
            public let repository: String
            public let `class`: String
            public let product: String
        }
    }
#endif
