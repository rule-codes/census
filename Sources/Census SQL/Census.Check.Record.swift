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
        public static func latest(repository: Census.Repository.ID?, kind: Census.Check.Kind?, state: Census.Check.State?) -> SQL.Expression<Self> {
            let lowered = repository?.underlying.lowercased()
            let named = kind?.rawValue
            let stated = state?.rawValue

            var grouped = Self.where { _ in true }
            if let lowered { grouped = grouped.where { $0.repository.eq(lowered) } }
            if let named { grouped = grouped.where { $0.kind.eq(named) } }
            return SQL.Expression(
                SQL::SQL.With {
                    grouped
                        .group { ($0.repository, $0.kind) }
                        .select { Census.Check.Latest.Columns(repository: $0.repository, kind: $0.kind, at: $0.at.max()) }
                } query: {
                    let joined = Self.join(Census.Check.Latest.all) { row, latest in
                        row.repository.eq(latest.repository) && row.kind.eq(latest.kind) && latest.at.is(row.at)
                    }
                    guard let stated else { return joined.select { row, _ in row } }
                    return joined.where { row, _ in row.state.eq(stated) }.select { row, _ in row }
                }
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

        public static func verdicts(of repositories: [String]) -> SQL.Expression<Self> {
            let verdicts = Census.Check.State.allCases.filter(\.isVerdict).map(\.description)
            let held = Self.where { $0.repository.in(repositories) && $0.state.in(verdicts) }
            return SQL.Expression(
                SQL::SQL.With {
                    held
                        .group { ($0.repository, $0.kind) }
                        .select { Census.Check.Latest.Columns(repository: $0.repository, kind: $0.kind, at: $0.at.max()) }
                } query: {
                    held.join(Census.Check.Latest.all) { row, latest in
                        row.repository.eq(latest.repository) && row.kind.eq(latest.kind) && latest.at.is(row.at)
                    }
                    .select { row, _ in row }
                }
            )
        }
    }
#endif

#if SQL
    extension Census.Check.Record {
        public static func later(than at: Time.Instant, kind: Census.Check.Kind, in repositories: [String]) -> some SQL::SQL.Statement<String> {
            Self.where { $0.repository.in(repositories) && $0.kind.eq(kind.rawValue) && $0.at.gt(at) }
                .group { $0.repository }
                .select { $0.repository }
        }
    }
#endif
