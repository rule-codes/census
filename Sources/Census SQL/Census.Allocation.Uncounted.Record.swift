#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Allocation.Uncounted {
        @Table("allocationUncounted")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let target: String
            public let declaration: String
            public let reason: String
            public let run: String
            public let at: Time.Instant

            public init(_ uncounted: Census.Allocation.Uncounted) {
                repository = uncounted.repository.underlying.lowercased()
                head = uncounted.head.rawValue
                target = uncounted.target
                declaration = uncounted.declaration
                reason = uncounted.reason
                run = uncounted.run
                at = uncounted.at
            }
        }
    }

    extension Census.Allocation.Uncounted {
        public init?(_ record: Record) {
            guard let head = Git.Object.ID(rawValue: record.head) else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                target: record.target,
                declaration: record.declaration,
                reason: record.reason,
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Allocation.Uncounted.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Allocation.Uncounted.Record {
        public static func latest(of repository: String) -> some SQL::SQL.Statement<Time.Instant?> {
            Self.where { $0.repository.eq(repository) }.select { $0.at.max() }
        }
    }
#endif

#if SQL
    extension Census.Allocation.Uncounted.Record {
        public static func later(than at: Time.Instant, in repositories: [String]) -> some SQL::SQL.Statement<String> {
            Self.where { $0.repository.in(repositories) && $0.at.gt(at) }.group { $0.repository }.select { $0.repository }
        }

        public static func removal(of repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.in(repositories) }.delete()
        }
    }
#endif
