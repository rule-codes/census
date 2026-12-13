#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Check {
        @Table("checks")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let kind: String
            public let state: String
            public let since: Time.Instant
            public let detail: String
            public let run: String
            public let at: Time.Instant

            public init(_ check: Census.Check) {
                repository = check.repository.underlying.lowercased()
                head = check.head.rawValue
                kind = check.kind.rawValue
                state = check.state.rawValue
                since = check.since
                detail = check.detail
                run = check.run
                at = check.at
            }
        }
    }

    extension Census.Check {
        public init?(_ record: Record) {
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let kind = Kind(rawValue: record.kind),
                let state = State(rawValue: record.state)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                kind: kind,
                state: state,
                since: record.since,
                detail: record.detail,
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Check.Record {
        public static func latest(
            repository: Census.Repository.ID?,
            kind: Census.Check.Kind?,
            state: Census.Check.State?
        ) -> SQL.Expression<Self> {
            var filters: [ISO.`9075`.Fragment] = []
            if let repository { filters.append("c.\"repository\" = \(bind: repository.underlying.lowercased())") }
            if let kind { filters.append("c.\"kind\" = \(bind: kind.rawValue)") }
            if let state { filters.append("c.\"state\" = \(bind: state.rawValue)") }
            var filter: ISO.`9075`.Fragment = ""
            for each in filters { filter.append(" AND \(each)") }
            return #sql(
                """
                SELECT c."repository", c."head", c."kind", c."state", c."since", c."detail", c."run", c."at"
                FROM \(Self.self) c
                WHERE c."at" = (
                    SELECT MAX(l."at") FROM \(Self.self) l WHERE l."repository" = c."repository" AND l."kind" = c."kind"
                )\(filter)
                """,
                as: Self.self
            )
        }
    }

    extension Census.Check.Record {
        public static func upsertion(_ rows: [Self]) -> SQL::SQL.Insert<Self, String> {
            let verdicts = Census.Check.State.allCases.filter(\.isVerdict).map(\.description)
            return Self.insert(
                values: { rows },
                onConflict: { ($0.repository, $0.head, $0.kind) },
                where: { _ in return [] },
                doUpdate: { row, excluded in
                    row.since = SQL::SQL.Case<Bool, Time.Instant>()
                        .when(Self.columns.state.eq(excluded.state), then: Self.columns.since)
                        .else(excluded.at)
                    row.state = excluded.state
                    row.detail = excluded.detail
                    row.run = excluded.run
                    row.at = excluded.at
                },
                where: { row, excluded in
                    (excluded.state.in(verdicts) && (!row.state.in(verdicts) || row.at.lte(excluded.at)))
                        || (!row.state.in(verdicts) && row.at.lte(excluded.at))
                }
            )
            .returning { $0.kind }
        }
    }

    extension Census.Check.Record {
        public static func latest(of repository: String, kind: Census.Check.Kind) -> some SQL::SQL.Statement<Time.Instant?> {
            Self.where { $0.repository.eq(repository) && $0.kind.eq(kind.rawValue) }.select { $0.at.max() }
        }

        public static func of(heads: [String]) -> SQL::SQL.Where<Self> {
            Self.where { $0.head.in(heads) }
        }

        public static func verdicts(of repositories: [String]) -> SQL::SQL.Where<Self> {
            let verdicts = Census.Check.State.allCases.filter(\.isVerdict).map(\.description)
            return Self.where { $0.repository.in(repositories) && $0.state.in(verdicts) }
        }
    }
#endif
