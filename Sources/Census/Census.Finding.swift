public import Tagged
extension Census {
    public struct Finding: Hashable, Sendable {
        public let rule: Census.Rule
        public let package: Census.Package.ID
        public let detail: String

        public init(rule: Census.Rule, package: Census.Package.ID, detail: String) {
            self.rule = rule
            self.package = package
            self.detail = detail
        }
    }
}
