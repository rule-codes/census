#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Finding {
        /// A row of a rule's answer. It names no table: findings are selected, never stored.
        @Selection
        public struct Record: Equatable, Sendable {
            public let rule: String
            public let package: String
            public let detail: String
        }
    }

    extension Census.Finding {
        /// A rule's query: a statement whose rows are findings.
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Finding {
        /// The finding a row holds; none when the row names a rule this build does not know.
        public init?(_ record: Record) {
            guard let rule = Census.Rule(rawValue: record.rule) else { return nil }
            self.init(rule: rule, package: .init(record.package), detail: record.detail)
        }
    }
#endif
