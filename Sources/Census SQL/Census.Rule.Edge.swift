#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Rule {
        @Table("edges")
        public struct Edge: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let sourceClass: String?
            public let sourceOrigin: String?
            public let targetOrigin: String?
            public let targetRepository: String
            public let targetClass: String
            public let product: String
        }
    }
#endif
