#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Time

    extension Census.Sweep.Plan {
        @Table("sweepPlans")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let run: String
            public let kind: String
            public let started: Time.Instant

            public init(_ plan: Census.Sweep.Plan) {
                run = plan.run
                kind = plan.kind.description
                started = plan.started
            }
        }
    }
#endif
