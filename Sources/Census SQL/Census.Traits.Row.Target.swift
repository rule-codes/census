#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Traits.Row {
        /// A row of ``Census/Traits/targets(of:)``.
        @Selection
        public struct Target: SQL::SQL.Table, Equatable, Sendable {
            public let package: String
            public let name: String
            public let gates: String
            public let reads: String
        }
    }
#endif
