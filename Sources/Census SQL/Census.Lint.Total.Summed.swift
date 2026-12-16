#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros

    extension Census.Lint.Total {
        @Selection
        public struct Summed: Equatable, Sendable {
            public let tool: String
            public let rule: String
            public let severity: String
            public let findings: Int?
            public let repositories: Int
        }
    }

    extension Census.Lint.Total.Summed {
        public static var all: some SQL::SQL.Statement<Self> {
            Census.Lint.Count.Record
                .group { ($0.tool, $0.rule, $0.severity) }
                .select { Columns(tool: $0.tool, rule: $0.rule, severity: $0.severity, findings: $0.findings.sum(), repositories: $0.repository.count()) }
        }
    }

    extension Census.Lint.Total {
        public init?(_ summed: Summed) {
            guard
                let tool = Census.Lint.Tool(rawValue: summed.tool),
                let severity = Census.Lint.Severity(rawValue: summed.severity),
                let findings = UInt(exactly: summed.findings ?? 0),
                let repositories = UInt(exactly: summed.repositories)
            else { return nil }
            self.init(tool: tool, rule: summed.rule, severity: severity, findings: Cardinal(findings), repositories: Cardinal(repositories))
        }
    }
#endif
