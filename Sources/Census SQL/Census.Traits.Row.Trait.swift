#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Traits.Row {
        /// A row of ``Census/Traits/traits(of:)``.
        @Selection
        public struct Trait: SQL::SQL.Table, Equatable, Sendable {
            public let package: String
            public let name: String
            public let enables: String
        }
    }
#endif
