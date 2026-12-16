#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Hop.Count {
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

    extension Census.Hop.Count.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Hop.Count.Record {
        public static func latest(of repository: String) -> some SQL::SQL.Statement<Time.Instant?> {
            Self.where { $0.repository.eq(repository) }.select { $0.at.max() }
        }
    }
#endif

#if SQL
    extension Census.Hop.Count.Record {
        public static func later(than at: Time.Instant, in repositories: [String]) -> some SQL::SQL.Statement<String> {
            Self.where { $0.repository.in(repositories) && $0.at.gt(at) }.group { $0.repository }.select { $0.repository }
        }

        public static func removal(of repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.in(repositories) }.delete()
        }
    }
#endif
