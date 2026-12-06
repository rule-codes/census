#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Traits.Row {
        /// A row of ``Census/Traits/products(of:)``.
        @Selection
        public struct Product: SQL::SQL.Table, Equatable, Sendable {
            public let package: String
            public let name: String
            public let targets: String
        }
    }
#endif
