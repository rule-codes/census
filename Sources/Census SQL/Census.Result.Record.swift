#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    public import Time
    import SQL_Macros
    public import Tagged

    extension Census.Result {
        @Table("results")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let sweep: Int
            public let repository: String
            public let head: String
            public let state: String
            public let reason: String
            public let detail: String
            public let tests: Int?
            public let testSeconds: Int?
            public let seconds: Int?

            public init(_ result: Census.Result, sweep: Census.Sweep.ID) {
                self.sweep = sweep.underlying
                repository = result.repository.underlying.lowercased()
                head = result.head.rawValue
                state = result.state.rawValue
                reason = result.reason?.rawValue ?? ""
                detail = result.state == .green ? "" : result.detail
                tests = result.tests.map { Int(clamping: $0) }
                testSeconds = result.testSeconds.map { Int(clamping: $0) }
                seconds = result.seconds.map { Int(clamping: $0) }
            }
        }
    }

    extension Census.Result {
        public init?(_ record: Record, of sweep: Census.Sweep.Held) {
            func cardinal(_ value: Int?) -> Cardinal? { value.flatMap { UInt(exactly: $0) }.map(Cardinal.init) }
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let state = Census.Check.State(rawValue: record.state)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                kind: sweep.kind,
                state: state,
                reason: Reason(rawValue: record.reason),
                detail: record.detail,
                tests: cardinal(record.tests),
                testSeconds: cardinal(record.testSeconds),
                seconds: cardinal(record.seconds),
                run: sweep.run,
                at: sweep.at
            )
        }
    }

    extension Census.Result.Record {
        public static var keys: some SQL::SQL.Statement<(Int, String)> {
            Self.order { ($0.sweep, $0.repository) }.select { ($0.sweep, $0.repository) }
        }

        public static func of(kind: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.sweep.in(Census.Sweep.Record.where { $0.kind.eq(kind) }.select { $0.id }) }
        }

        public static func of(kind: String, from: Time.Instant, to: Time.Instant) -> SQL::SQL.Where<Self> {
            Self.where { $0.sweep.in(Census.Sweep.Record.of(kind: kind, from: from, to: to).select { $0.id }) }
        }

        public static func of(kind: String, outside newest: Cardinal) -> SQL::SQL.Where<Self> {
            let kept = Census.Sweep.Record.newest(kind: kind, count: Int(clamping: newest))
            return Self.where { $0.sweep.in(Census.Sweep.Record.where { $0.kind.eq(kind) && !$0.id.in(kept) }.select { $0.id }) }
        }

        public static func of(sweep: Census.Sweep.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.sweep.eq(sweep.underlying) }
        }

        public static func states(of sweeps: some SQL::SQL.Statement<Int>) -> some SQL::SQL.Statement<(Int, String, String, String)> {
            Self.where { $0.sweep.in(sweeps) }.select { ($0.sweep, $0.repository, $0.head, $0.state) }
        }

        public static func of(repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of sweep: Census.Sweep.ID, keeping repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            if repositories.isEmpty { return Self.where { $0.sweep.eq(sweep.underlying) }.delete() }
            return Self.where { $0.sweep.eq(sweep.underlying) && !$0.repository.in(repositories) }.delete()
        }
    }
#endif

#if SQL
    extension Census.Result.Record {
        public static func upsertion(_ rows: [Self]) -> SQL::SQL.Insert<Self, ()> {
            Self.insert(
                values: { rows },
                onConflict: { ($0.repository, $0.sweep) },
                doUpdate: { row, excluded in
                    row.head = excluded.head
                    row.state = excluded.state
                    row.reason = excluded.reason
                    row.detail = excluded.detail
                    row.tests = excluded.tests
                    row.testSeconds = excluded.testSeconds
                    row.seconds = excluded.seconds
                }
            )
        }
    }
#endif
