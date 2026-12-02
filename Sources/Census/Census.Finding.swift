public import Tagged
extension Census {
    /// One place a fleet breaks a rule. Findings are never stored: each is an answer to a rule's query over a run.
    public struct Finding: Hashable, Sendable {
        public let rule: Census.Rule
        public let package: Census.Package.ID
        /// What in the package breaks the rule: a dependency, a type path, a target.
        public let detail: String

        public init(rule: Census.Rule, package: Census.Package.ID, detail: String) {
            self.rule = rule
            self.package = package
            self.detail = detail
        }
    }
}
