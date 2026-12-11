#if SQL
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Sweep.Plan.Part {
        @Table("sweepPlanRepositories")
        public struct Repository: SQL::SQL.Table, Equatable, Sendable {
            public let run: String
            public let position: Int
            public let place: Int
            public let repository: String

            public init(run: String, position: Int, place: Int, repository: String) {
                self.run = run
                self.position = position
                self.place = place
                self.repository = repository
            }
        }
    }
#endif
