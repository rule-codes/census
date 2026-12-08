#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Hop.Count {
        /// The latest hop count of a repository. Its repository is lowercased.
        @Table("hopCounts")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let functions: Int
            public let switches: Int
            public let spawns: Int
            public let unknown: Int
            public let neither: Int
            public let run: String
            public let at: Time.Instant

            public init(_ count: Census.Hop.Count) {
                repository = count.repository.underlying.lowercased()
                head = count.head.rawValue
                functions = Int(clamping: count.functions)
                switches = Int(clamping: count.switches)
                spawns = Int(clamping: count.spawns)
                unknown = Int(clamping: count.unknown)
                neither = Int(clamping: count.neither)
                run = count.run
                at = count.at
            }
        }
    }

    extension Census.Hop.Count {
        /// The count a row holds; none when its head is no commit or a number is negative.
        public init?(_ record: Record) {
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let functions = UInt(exactly: record.functions),
                let switches = UInt(exactly: record.switches),
                let spawns = UInt(exactly: record.spawns),
                let unknown = UInt(exactly: record.unknown),
                let neither = UInt(exactly: record.neither)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                functions: Cardinal(functions),
                switches: Cardinal(switches),
                spawns: Cardinal(spawns),
                unknown: Cardinal(unknown),
                neither: Cardinal(neither),
                run: record.run,
                at: record.at
            )
        }
    }
#endif
