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
            let lowered = repository?.underlying.lowercased()
            let named = tool?.rawValue
            var grouped = Self.where { _ in true }
            if let lowered { grouped = grouped.where { $0.repository.eq(lowered) } }
            if let named { grouped = grouped.where { $0.tool.eq(named) } }
            return SQL.Expression(
                SQL::SQL.With {
                    grouped
                        .group { ($0.repository, $0.tool) }
                        .select { Census.Lint.Latest.Columns(repository: $0.repository, tool: $0.tool, at: $0.at.max()) }
                } query: {
                    Self.join(Census.Lint.Latest.all) { row, latest in
                        row.repository.eq(latest.repository) && row.tool.eq(latest.tool) && latest.at.is(row.at)
                    }
                    .select { row, _ in row }
                }
            )
        }
    }

    extension Census.Lint.Record {
        public static func upsertion(_ rows: [Self]) -> SQL::SQL.Insert<Self, ()> {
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
        }
    }

    extension Census.Lint.Record {
        public static func removal(of repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.in(repositories) }.delete()
        }

        public static func of(heads: [String]) -> SQL::SQL.Where<Self> {
            Self.where { $0.head.in(heads) }
        }
    }
#endif

#if SQL
    extension Census.Lint.Record {
        public static func latestCount(in repositories: [String]) -> some SQL::SQL.Statement<Int> {
            SQL::SQL.With {
                Self.where { $0.repository.in(repositories) }
                    .group { ($0.repository, $0.tool) }
                    .select { Census.Lint.Latest.Columns(repository: $0.repository, tool: $0.tool, at: $0.at.max()) }
            } query: {
                Self.join(Census.Lint.Latest.all) { row, latest in
                    row.repository.eq(latest.repository) && row.tool.eq(latest.tool) && latest.at.is(row.at)
                }
                .select { row, _ in row.repository.count() }
            }
        }

        public static func replaced(in repositories: [String], run: String, at: Time.Instant) -> some SQL::SQL.Statement<(String, String)> {
            SQL::SQL.With {
                Self.where { $0.repository.in(repositories) }
                    .group { ($0.repository, $0.tool) }
                    .select { Census.Lint.Latest.Columns(repository: $0.repository, tool: $0.tool, at: $0.at.max()) }
            } query: {
                Self.join(Census.Lint.Latest.all) { row, latest in
                    row.repository.eq(latest.repository) && row.tool.eq(latest.tool) && latest.at.is(row.at)
                }
                .where { row, _ in row.run.eq(run) && row.at.eq(at) }
                .select { row, _ in (row.repository, row.tool) }
            }
        }
    }
#endif
