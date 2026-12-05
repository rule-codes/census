#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Lint.Count {
        /// A rule's count in the latest lint of a repository and tool, unique by repository, tool, rule and severity.
        /// Its repository is lowercased.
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
        /// The count a row holds; none when the row names a head, tool or severity this build does not read.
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
#endif
