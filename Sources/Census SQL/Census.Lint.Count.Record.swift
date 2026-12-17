#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Lint.Count {
        @Table("lintRules")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let head: String
            public let tool: String
            public let rule: String
            public let severity: String
            public let findings: Int
            public let run: String
            public let at: Time.Instant

            public init(_ count: Census.Lint.Count) {
                repository = count.repository.underlying.lowercased()
                head = count.head.rawValue
                tool = count.tool.rawValue
                rule = count.rule
                severity = count.severity.rawValue
                findings = Int(clamping: count.findings)
                run = count.run
                at = count.at
            }
        }
    }

    extension Census.Lint.Count {
        public init?(_ record: Record) {
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let tool = Census.Lint.Tool(rawValue: record.tool),
                let severity = Census.Lint.Severity(rawValue: record.severity),
                let findings = UInt(exactly: record.findings)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                tool: tool,
                rule: record.rule,
                severity: severity,
                findings: Cardinal(findings),
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Lint.Count.Record {
        public static func removal(tool: String, repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.tool.eq(tool) && $0.repository.in(repositories) }.delete()
        }

        public static func removal(of repositories: [String]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.in(repositories) }.delete()
        }

        public static func of(repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func of(rule: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.rule.eq(rule) }
        }
    }
#endif
