#if SQL
    public import Cardinal
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Sweep.Plan.Part {
        @Table("sweepPlanParts")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let run: String
            public let position: Int
            public let part: String

            public init(_ part: Census.Sweep.Plan.Part, of run: String, at position: Cardinal) {
                self.run = run
                self.position = Int(clamping: position)
                self.part = part.id
            }
        }
    }
#endif
