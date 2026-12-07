#if SQL
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Allocation.Uncounted {
        /// A declaration the latest allocation count of a repository did not count. Its repository is lowercased.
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
        /// The declaration a row holds; none when its head is no commit.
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
#endif
