#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Traits.Row {
        /// A row of ``Census/Traits/requirements(of:)``.
        @Selection
        public struct Requirement: SQL::SQL.Table, Equatable, Sendable {
            public let package: String
            public let target: String
            public let kind: String
            public let name: String
            public let provider: String?
            public let traits: String
        }
    }
#endif
