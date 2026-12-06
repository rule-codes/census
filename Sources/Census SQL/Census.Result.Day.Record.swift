#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Result.Day {
        /// A day's row, unique by repository, kind and day, kept 90 days. Its repository is lowercased.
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
        /// The day a row holds; none when the row names a kind this build does not read.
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
#endif
