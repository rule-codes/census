#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Result {
        @Selection
        public struct Swept: Equatable, Sendable {
            public let sweep: Int
            public let repository: String
            public let head: String
            public let state: String
            public let reason: String
            public let detail: String
            public let tests: Int?
            public let testSeconds: Int?
            public let seconds: Int?
            public let run: String
            public let at: Time.Instant
        }
    }

    extension Census.Result {
        public init?(_ swept: Swept, kind: Census.Check.Kind) {
            func cardinal(_ value: Int?) -> Cardinal? { value.flatMap { UInt(exactly: $0) }.map(Cardinal.init) }
            guard
                let head = Git.Object.ID(rawValue: swept.head),
                let state = Census.Check.State(rawValue: swept.state)
            else { return nil }
            self.init(
                repository: .init(swept.repository),
                head: head,
                kind: kind,
                state: state,
                reason: Reason(rawValue: swept.reason),
                detail: swept.detail,
                tests: cardinal(swept.tests),
                testSeconds: cardinal(swept.testSeconds),
                seconds: cardinal(swept.seconds),
                run: swept.run,
                at: swept.at
            )
        }
    }

    extension Census.Result.Swept {
        public static func of(kind: String) -> some SQL::SQL.Statement<Self> {
            Census.Result.Record
                .join(Census.Sweep.Record.all) { r, s in r.sweep.eq(s.id) && s.kind.eq(kind) }
                .order { r, s in (s.id, r.repository) }
                .select { r, s in Self.columns(r, s) }
        }

        public static func of(kind: String, from: Time.Instant, to: Time.Instant) -> some SQL::SQL.Statement<Self> {
            Census.Result.Record
                .join(Census.Sweep.Record.all) { r, s in
                    let kinded: some SQL::SQL.Query.Expression<Bool> = r.sweep.eq(s.id) && s.kind.eq(kind)
                    return kinded && s.at.gte(from) && s.at.lt(to)
                }
                .order { r, s in (s.id, r.repository) }
                .select { r, s in Self.columns(r, s) }
        }

        public static func of(kind: String, outside kept: [Int]) -> some SQL::SQL.Statement<Self> {
            Census.Result.Record
                .join(Census.Sweep.Record.all) { r, s in r.sweep.eq(s.id) && s.kind.eq(kind) && !s.id.in(kept) }
                .order { r, s in (s.at.desc(), s.id.desc(), r.repository) }
                .select { r, s in Self.columns(r, s) }
        }

        static func columns(_ r: Census.Result.Record.TableColumns, _ s: Census.Sweep.Record.TableColumns) -> Columns {
            Columns(
                sweep: r.sweep,
                repository: r.repository,
                head: r.head,
                state: r.state,
                reason: r.reason,
                detail: r.detail,
                tests: r.tests,
                testSeconds: r.testSeconds,
                seconds: r.seconds,
                run: s.run,
                at: s.at
            )
        }
    }
#endif
