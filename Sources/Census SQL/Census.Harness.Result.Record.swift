#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Harness.Result {
        /// The latest result of the harness in a repository for a tool, unique by repository and tool. Its repository
        /// is lowercased.
        @Table("harnessResults")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let tool: String
            public let head: String
            public let verdict: String
            public let reason: String
            public let before: Int
            public let after: Int
            public let run: String
            public let at: Time.Instant

            public init(_ result: Census.Harness.Result) {
                repository = result.repository.underlying.lowercased()
                tool = result.tool
                head = result.head.rawValue
                verdict = result.verdict
                reason = result.reason
                before = Int(clamping: result.before)
                after = Int(clamping: result.after)
                run = result.run
                at = result.at
            }
        }
    }

    extension Census.Harness.Result {
        /// The result a row holds; none when its head is no commit or a count is negative.
        public init?(_ record: Record) {
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let before = UInt(exactly: record.before),
                let after = UInt(exactly: record.after)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                tool: record.tool,
                verdict: record.verdict,
                reason: record.reason,
                before: Cardinal(before),
                after: Cardinal(after),
                run: record.run,
                at: record.at
            )
        }
    }
#endif
