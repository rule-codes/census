#if SQL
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
#endif
