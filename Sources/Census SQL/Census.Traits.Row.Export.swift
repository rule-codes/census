#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Traits.Row {
        /// A row of ``Census/Traits/exports(of:)``.
        @Selection
        public struct Export: SQL::SQL.Table, Equatable, Sendable {
            public let package: String
            public let target: String
            public let module: String
        }
    }
#endif
