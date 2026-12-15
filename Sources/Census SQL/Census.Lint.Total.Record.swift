#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Lint.Total {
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

    extension Census.Lint.Total.Record {
        public static func of(sweep: Census.Sweep.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.sweep.eq(sweep.underlying) }
        }

        public static func removal(outside sweeps: [Int]) -> SQL::SQL.DeleteOf<Self> {
            Self.where { !$0.sweep.in(sweeps) }.delete()
        }
    }
#endif
