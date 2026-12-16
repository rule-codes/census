#if SQL
    public import Census
    public import GitHub
    public import SQL
    import SQL_Macros
    public import Time

    extension Census.Exception.Issue {
        @Table("issues")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let issue: String
            public let state: String
            public let at: Time.Instant

            public init(_ issue: Census.Exception.Issue, state: GitHub.Issue.State, at: Time.Instant) {
                self.issue = issue.description
                self.state = state.rawValue
                self.at = at
            }
        }
    }

    extension Census.Exception.Issue.Record {
        public static func upsertion(_ rows: [Self]) -> SQL::SQL.Insert<Self, String> {
            Self.insert(
                values: { rows },
                onConflict: { $0.issue },
                where: { _ in return [] },
                doUpdate: { row, excluded in
                    row.state = excluded.state
                    row.at = excluded.at
                },
                where: { row, excluded in row.at.lte(excluded.at) }
            )
            .returning { $0.issue }
        }
    }
#endif
