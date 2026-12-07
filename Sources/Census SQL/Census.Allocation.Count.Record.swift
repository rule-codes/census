#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Allocation.Count {
        /// A counted call of the latest allocation count of a repository. Its repository is lowercased.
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
        /// The count a row holds; none when its head is no commit or a number is negative.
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
#endif
