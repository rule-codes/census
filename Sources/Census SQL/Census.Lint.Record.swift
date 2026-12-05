#if SQL
    public import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Lint {
        /// A lint count's row, unique by repository, head and tool. Its repository is lowercased, as GitHub compares
        /// names, so a read compares it by plain equality and its indexes serve. It names no revision and no run of the
        /// census, so pruning the runs leaves it.
        @Table("lint")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let tool: String
            public let measured: Bool
            public let findings: Int
            public let notes: Int
            public let run: String
            public let at: Time.Instant

            public init(_ lint: Census.Lint) {
                repository = lint.repository.underlying.lowercased()
                head = lint.head.rawValue
                tool = lint.tool.rawValue
                measured = lint.measured
                findings = Int(clamping: lint.findings)
                notes = Int(clamping: lint.notes)
                run = lint.run
                at = lint.at
            }
        }
    }

    extension Census.Lint {
        /// The count a row holds; none when the row names a head or tool this build does not read, or a negative
        /// count.
        public init?(_ record: Record) {
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let tool = Tool(rawValue: record.tool),
                let findings = UInt(exactly: record.findings),
                let notes = UInt(exactly: record.notes)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                tool: tool,
                measured: record.measured,
                findings: Cardinal(findings),
                notes: Cardinal(notes),
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Lint.Record {
        /// The latest count of each repository for each tool, as rows in no order: for each repository and tool the row
        /// of the latest `at`, then kept when it is of `repository`, compared as GitHub compares names, and of `tool`,
        /// each when given. A text `ORDER BY` follows the database's collation, so the caller orders.
        public static func latest(repository: Census.Repository.ID?, tool: Census.Lint.Tool?) -> SQL.Expression<Self> {
            var filters: [ISO.`9075`.Fragment] = []
            if let repository { filters.append("c.\"repository\" = \(bind: repository.underlying.lowercased())") }
            if let tool { filters.append("c.\"tool\" = \(bind: tool.rawValue)") }
            var filter: ISO.`9075`.Fragment = ""
            for each in filters { filter.append(" AND \(each)") }
            return #sql(
                """
                SELECT c."repository", c."head", c."tool", c."measured", c."findings", c."notes", c."run", c."at"
                FROM \(Self.self) c
                WHERE c."at" = (
                    SELECT MAX(l."at") FROM \(Self.self) l WHERE l."repository" = c."repository" AND l."tool" = c."tool"
                )\(filter)
                """,
                as: Self.self
            )
        }
    }
#endif
