public import Tagged

extension Census.Worklist {
    /// One thing to do: a finding, and what is done about its rule.
    public struct Item: Hashable, Sendable {
        public let rule: Census.Rule
        public let package: Census.Package.ID
        public let action: Census.Rule.Action
        public let detail: String

        public init(rule: Census.Rule, package: Census.Package.ID, action: Census.Rule.Action, detail: String) {
            self.rule = rule
            self.package = package
            self.action = action
            self.detail = detail
        }
    }
}

extension Census.Worklist.Item {
    /// The item a finding is.
    public init(_ finding: Census.Finding) {
        self.init(rule: finding.rule, package: finding.package, action: .init(finding.rule), detail: finding.detail)
    }
}
