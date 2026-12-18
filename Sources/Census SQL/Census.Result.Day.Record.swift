#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Result.Day {
        @Table("resultDays")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let kind: String
            public let day: Int
            public let sweeps: Int
            public let green: Int
            public let red: Int
            @Column("medianTestSeconds")
            public let median: Int?
            @Column("longestTestSeconds")
            public let longest: Int?

            public init(_ day: Census.Result.Day) {
                repository = day.repository.underlying.lowercased()
                kind = day.kind.rawValue
                self.day = day.day.underlying
                sweeps = Int(clamping: day.sweeps)
                green = Int(clamping: day.green)
                red = Int(clamping: day.red)
                median = day.median.map { Int(clamping: $0) }
                longest = day.longest.map { Int(clamping: $0) }
            }
        }
    }

    extension Census.Result.Day {
        public init?(_ record: Record) {
            func cardinal(_ value: Int?) -> Cardinal? { value.flatMap { UInt(exactly: $0) }.map(Cardinal.init) }
            guard
                let kind = Census.Check.Kind(rawValue: record.kind),
                let sweeps = cardinal(record.sweeps),
                let green = cardinal(record.green),
                let red = cardinal(record.red)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                kind: kind,
                day: .init(record.day),
                sweeps: sweeps,
                green: green,
                red: red,
                median: cardinal(record.median),
                longest: cardinal(record.longest)
            )
        }
    }

    extension Census.Result.Day.Record {
        public static func of(repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func of(repository: String, kind: String?) -> SQL::SQL.SelectOf<Self> {
            Self.where {
                if let kind { $0.repository.eq(repository) && $0.kind.eq(kind) } else { $0.repository.eq(repository) }
            }
            .order { ($0.day.desc(), $0.kind) }
        }

        public static func removal(before day: Census.Result.Day.Number) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.day.lt(day.underlying) }.delete()
        }
    }
#endif
