#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Finding {
        /// One stored rule finding of a run, derived when the run or placements are written.
        @Table("runFindings")
        public struct Stored: SQL::SQL.Table, Equatable, Sendable {
            public let run: Int
            public let rule: String
            public let package: String
            public let detail: String

            public init(_ finding: Census.Finding, run: Census.Run.ID) {
                self.run = run.underlying
                self.rule = finding.rule.rawValue
                self.package = finding.package.underlying
                self.detail = finding.detail
            }
        }
    }

    extension Census.Finding {
        /// The finding a stored row holds; none when the row names a rule this build does not know.
        public init?(_ stored: Stored) {
            guard let rule = Census.Rule(rawValue: stored.rule) else { return nil }
            self.init(rule: rule, package: .init(stored.package), detail: stored.detail)
        }
    }
#endif
