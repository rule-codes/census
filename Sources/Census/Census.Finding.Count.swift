public import Cardinal
import Tagged

extension Census.Finding {
    /// How much one rule found: its findings, and how many packages and how many details they name. One package may
    /// break a rule several times, and one detail, such as a duplicated path, belongs to several packages.
    public struct Count: Hashable, Sendable {
        public let rule: Census.Rule
        public let findings: Cardinal
        public let packages: Cardinal
        public let details: Cardinal

        public init(rule: Census.Rule, findings: Cardinal, packages: Cardinal, details: Cardinal) {
            self.rule = rule
            self.findings = findings
            self.packages = packages
            self.details = details
        }
    }
}

extension Census.Finding.Count {
    /// What `rule` found among `findings`.
    public init(of rule: Census.Rule, in findings: [Census.Finding]) {
        let own = findings.filter { $0.rule == rule }
        self.init(
            rule: rule,
            findings: Cardinal(UInt(own.count)),
            packages: Cardinal(UInt(Set(own.map(\.package)).count)),
            details: Cardinal(UInt(Set(own.map(\.detail)).count))
        )
    }
}

extension Census.Finding.Count: CustomStringConvertible {
    public var description: String {
        "\(rule.rawValue): \(findings) findings, \(packages) packages, \(details) details"
    }
}
