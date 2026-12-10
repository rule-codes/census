#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Traits.Row {
        @Selection
        public struct Dependency: SQL::SQL.Table, Equatable, Sendable {
            public let package: String
            public let identity: String
            public let traits: String
            public let conditions: String
            public let source: String?
            public let location: String
            public let built: Bool
        }
    }
#endif
