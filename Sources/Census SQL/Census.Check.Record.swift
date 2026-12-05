#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Check {
        /// A check's row, unique by repository, head and kind. Its repository is lowercased, as GitHub compares names,
        /// so a read compares it by plain equality and its indexes serve. It names no revision and no run of the census,
        /// so pruning the runs leaves it.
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
        /// The check a row holds; none when the row names a head, kind or state this build does not read.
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
        /// The latest check of each repository on each kind, as rows in no order: for each repository and kind the row
        /// of the latest `at`, then kept when it is of `repository`, compared as GitHub compares names, of `kind` and
        /// in `state`, each when given. A text `ORDER BY` follows the database's collation, so the caller orders.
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
#endif
