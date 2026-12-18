#if SQL
    public import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged
    public import Time

    extension Census.Sweep {
        @Table("sweeps")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let id: Int
            public let kind: String
            public let run: String
            public let started: Time.Instant?
            public let at: Time.Instant
            public let partial: Bool
            public let rule: String
            public let swift: String
            public let image: String
            public let results: Int
            public let green: Int
            public let red: Int

            public init(_ sweep: Census.Sweep, id: Census.Sweep.ID) {
                self.id = id.underlying
                kind = sweep.kind.rawValue
                run = sweep.run
                started = sweep.started
                at = sweep.at
                partial = sweep.partial
                rule = sweep.rule
                swift = sweep.swift
                image = sweep.image
                results = sweep.results.count
                green = sweep.results.count { $0.state == .green }
                red = sweep.results.count { $0.state == .red }
            }
        }
    }

    extension Census.Sweep.Held {
        public init?(_ record: Census.Sweep.Record) {
            guard
                let kind = Census.Check.Kind(rawValue: record.kind),
                let results = UInt(exactly: record.results),
                let green = UInt(exactly: record.green),
                let red = UInt(exactly: record.red)
            else { return nil }
            self.init(
                id: .init(record.id),
                kind: kind,
                run: record.run,
                started: record.started,
                at: record.at,
                partial: record.partial,
                rule: record.rule,
                swift: record.swift,
                image: record.image,
                results: .init(results),
                green: .init(green),
                red: .init(red)
            )
        }
    }

    extension Census.Sweep.Record {
        public static func of(_ id: Census.Sweep.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.id.eq(id.underlying) }
        }

        public static func of(run: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.run.eq(run) }
        }

        public static func of(kind: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.kind.eq(kind) }
        }

        public static func among(newest count: Cardinal, kind: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.id.in(Self.newest(kind: kind, count: Int(clamping: count))) }
        }

        public static func of(kind: String, from: Time.Instant, to: Time.Instant) -> SQL::SQL.Where<Self> {
            Self.where { $0.kind.eq(kind) && $0.at.gte(from) && $0.at.lt(to) }
        }

        public static var last: some SQL::SQL.Statement<Int?> {
            Self.select { $0.id.max() }
        }

        public static var newest: some SQL::SQL.Statement<Time.Instant?> {
            Self.select { $0.at.max() }
        }
    }

    extension Census.Sweep.Record {
        public static func listed(kind: String?, sweep: Int?, limit: Cardinal) -> SQL::SQL.SelectOf<Self> {
            var listed = Self.where { _ in true }
            if let kind { listed = listed.where { $0.kind.eq(kind) } }
            if let sweep { listed = listed.where { $0.id.eq(sweep) } }
            return listed.order { $0.id.desc() }.limit(Int(clamping: limit))
        }
    }

    extension Census.Sweep.Held {
        public init?(_ record: Census.Sweep.Record, spent: [Int: (jobs: Int, ran: Int?, waited: Int?)]) {
            guard let held = Self(record) else { return nil }
            let sums = spent[record.id].map { (ran: Int64($0.ran ?? 0), waited: Int64($0.waited ?? 0)) }
            self.init(
                id: held.id,
                kind: held.kind,
                run: held.run,
                started: held.started,
                at: held.at,
                partial: held.partial,
                rule: held.rule,
                swift: held.swift,
                image: held.image,
                results: held.results,
                green: held.green,
                red: held.red,
                ran: sums?.ran,
                waited: sums?.waited
            )
        }
    }
#endif

#if SQL
    extension Census.Sweep.Record {
        public static func latest(kind: String) -> some SQL::SQL.Statement<Time.Instant?> {
            Self.where { $0.kind.eq(kind) }.select { $0.at.max() }
        }

        public static func newest(kind: String, count: Int) -> some SQL::SQL.Statement<Int> {
            Self.where { $0.kind.eq(kind) }
                .order { ($0.at.desc(), $0.id.desc()) }
                .limit(count)
                .select { $0.id }
        }

        public static func last(kind: String, count: Int) -> some SQL::SQL.Statement<(Int, String, Time.Instant?, Time.Instant)> {
            Self.where { $0.kind.eq(kind) }.order { $0.id.desc() }.limit(count).select { ($0.id, $0.run, $0.started, $0.at) }
        }

        public static func lastIDs(kind: String, count: Int) -> some SQL::SQL.Statement<Int> {
            Self.where { $0.kind.eq(kind) }.order { $0.id.desc() }.limit(count).select { $0.id }
        }

    }
#endif

#if SQL
    extension Census.Sweep.Record {
        public init(_ header: Census.Sweep.Header, id: Census.Sweep.ID, results: Int, green: Int, red: Int) {
            self.id = id.underlying
            kind = header.kind.rawValue
            run = header.run
            started = header.started
            at = header.at
            partial = header.partial
            rule = header.rule
            swift = header.swift
            image = header.image
            self.results = results
            self.green = green
            self.red = red
        }
    }
#endif
