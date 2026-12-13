#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    import Tagged

    extension Census.Finding {
        @Selection
        public struct Record: Equatable, Sendable {
            public let rule: String
            public let package: String
            public let detail: String
        }
    }

    extension Census.Finding {
        public typealias Statement = SQL.Expression<Record>
    }

    extension Census.Finding {
        public init?(_ record: Record) {
            guard let rule = Census.Rule(rawValue: record.rule) else { return nil }
            self.init(rule: rule, package: .init(record.package), detail: record.detail)
        }
    }
#endif
