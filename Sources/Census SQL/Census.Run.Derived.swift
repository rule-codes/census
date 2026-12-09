#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Run {
        /// Marks a run whose derived catalogue (`runCatalogue`) and findings (`runFindings`) are stored.
        @Table("runDerived")
        public struct Derived: SQL::SQL.Table, Equatable, Sendable {
            public let run: Int

            public init(run: Census.Run.ID) {
                self.run = run.underlying
            }
        }
    }
#endif
