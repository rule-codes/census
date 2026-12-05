public import Cardinal

extension Census.Lint {
    /// The fleet's count of one rule at one severity for one tool: its findings, and how many repositories hold one.
    public struct Total: Hashable, Sendable {
        public let tool: Census.Lint.Tool
        public let rule: String
        public let severity: Census.Lint.Severity
        public let findings: Cardinal
        public let repositories: Cardinal

        public init(tool: Census.Lint.Tool, rule: String, severity: Census.Lint.Severity, findings: Cardinal, repositories: Cardinal) {
            self.tool = tool
            self.rule = rule
            self.severity = severity
            self.findings = findings
            self.repositories = repositories
        }
    }
}

extension Census.Lint.Total {
    /// The totals of `counts`, each tool, rule and severity once, the most findings first, then by tool and rule.
    public static func of(_ counts: [Census.Lint.Count]) -> [Self] {
        var findings: [String: (Census.Lint.Tool, String, Census.Lint.Severity, UInt, UInt)] = [:]
        for count in counts {
            let key = "\(count.tool.rawValue)\u{0}\(count.rule)\u{0}\(count.severity.rawValue)"
            let held = findings[key] ?? (count.tool, count.rule, count.severity, 0, 0)
            findings[key] = (held.0, held.1, held.2, held.3 + UInt(clamping: Int(clamping: count.findings)), held.4 + 1)
        }
        return findings.values
            .map { Self(tool: $0.0, rule: $0.1, severity: $0.2, findings: Cardinal($0.3), repositories: Cardinal($0.4)) }
            .sorted(by: Self.precedes)
    }

    /// The order totals are answered in: the most findings first, then by tool, rule and severity.
    public static func precedes(_ first: Self, _ second: Self) -> Bool {
        if first.findings != second.findings { return first.findings > second.findings }
        if first.tool != second.tool { return first.tool.rawValue < second.tool.rawValue }
        if first.rule != second.rule { return first.rule.utf8.lexicographicallyPrecedes(second.rule.utf8) }
        return first.severity.rawValue < second.severity.rawValue
    }
}
