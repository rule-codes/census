#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Sweep.Plan.Part {
        @Table("sweepPlanParts")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let run: String
            public let position: Int
            public let part: String

            public init(run: String, position: Int, part: String) {
                self.run = run
                self.position = position
                self.part = part
            }
        }
    }
#endif
