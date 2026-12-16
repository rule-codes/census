#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Allocation.Count {
        @Table("allocationCounts")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let target: String
            public let call: String
            public let count: Int
            public let expected: Int
            public let held: Bool
            public let run: String
            public let at: Time.Instant

            public init(_ count: Census.Allocation.Count) {
                repository = count.repository.underlying.lowercased()
                head = count.head.rawValue
                target = count.target
                call = count.call
                self.count = Int(clamping: count.count)
                expected = Int(clamping: count.expected)
                held = count.held
                run = count.run
                at = count.at
            }
        }
    }

    extension Census.Allocation.Count {
        public init?(_ record: Record) {
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let count = UInt(exactly: record.count),
                let expected = UInt(exactly: record.expected)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                target: record.target,
                call: record.call,
                count: Cardinal(count),
                expected: Cardinal(expected),
                held: record.held,
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Allocation.Count.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Allocation.Count.Record {
        public static func latest(of repository: String) -> some SQL::SQL.Statement<Time.Instant?> {
            Self.where { $0.repository.eq(repository) }.select { $0.at.max() }
        }
    }
#endif

#if SQL
    extension Census.Allocation.Count.Record {
        public static func later(than at: Time.Instant, in repositories: [String]) -> some SQL::SQL.Statement<String> {
            Self.where { $0.repository.in(repositories) && $0.at.gt(at) }.group { $0.repository }.select { $0.repository }
        }

        public static func removal(of repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.in(repositories) }.delete()
        }
    }
#endif
