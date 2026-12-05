#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Lint.Total {
        /// The fleet's total of one tool, rule and severity after a sweep that linted, by the sweep's number; kept for
        /// good.
        @Table("lintTotals")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let sweep: Int
            public let tool: String
            public let rule: String
            public let severity: String
            public let findings: Int
            public let repositories: Int

            public init(_ total: Census.Lint.Total, sweep: Census.Sweep.ID) {
                self.sweep = sweep.underlying
                tool = total.tool.rawValue
                rule = total.rule
                severity = total.severity.rawValue
                findings = Int(clamping: total.findings)
                repositories = Int(clamping: total.repositories)
            }
        }
    }

    extension Census.Lint.Total {
        /// The total a row holds; none when it names a tool or severity this build does not read.
        public init?(_ record: Record) {
            guard
                let tool = Census.Lint.Tool(rawValue: record.tool),
                let severity = Census.Lint.Severity(rawValue: record.severity),
                let findings = UInt(exactly: record.findings),
                let repositories = UInt(exactly: record.repositories)
            else { return nil }
            self.init(tool: tool, rule: record.rule, severity: severity, findings: Cardinal(findings), repositories: Cardinal(repositories))
        }
    }
#endif
