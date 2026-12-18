#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Harness.Result {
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

    extension Census.Harness.Result.Record {
        public static func of(repository: String?, tool: String?) -> SQL::SQL.SelectOf<Self> {
            var found = Self.where { _ in true }
            if let repository { found = found.where { $0.repository.eq(repository) } }
            if let tool { found = found.where { $0.tool.eq(tool) } }
            return found.order { ($0.repository, $0.tool) }
        }

        public static func upsertion(_ rows: [Self]) -> SQL::SQL.Insert<Self, ()> {
            Self.insert(
                values: { rows },
                onConflict: { ($0.repository, $0.tool) },
                where: { _ in return [] },
                doUpdate: { row, excluded in
                    row.head = excluded.head
                    row.verdict = excluded.verdict
                    row.reason = excluded.reason
                    row.before = excluded.before
                    row.after = excluded.after
                    row.run = excluded.run
                    row.at = excluded.at
                },
                where: { row, excluded in row.at.lte(excluded.at) }
            )
        }
    }
#endif
