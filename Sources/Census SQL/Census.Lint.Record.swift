#if SQL
    public import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Lint {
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

    extension Census.Lint.Record {
        public static func upsertion(_ rows: [Self]) -> SQL::SQL.Insert<Self, String> {
            Self.insert(
                values: { rows },
                onConflict: { ($0.repository, $0.head, $0.tool) },
                where: { _ in return [] },
                doUpdate: { row, excluded in
                    row.measured = excluded.measured
                    row.findings = excluded.findings
                    row.notes = excluded.notes
                    row.run = excluded.run
                    row.at = excluded.at
                },
                where: { row, excluded in row.at.lte(excluded.at) }
            )
            .returning { $0.tool }
        }
    }

    extension Census.Lint.Record {
        public static func of(heads: [String]) -> SQL::SQL.Where<Self> {
            Self.where { $0.head.in(heads) }
        }
    }
#endif
