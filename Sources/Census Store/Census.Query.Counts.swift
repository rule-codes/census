#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Counts: Sendable {
            public let repository: Census.Repository.ID?
            public let tool: Census.Lint.Tool?
            public let rule: Swift.String?

            public init(repository: Census.Repository.ID?, tool: Census.Lint.Tool?, rule: Swift.String?) {
                self.repository = repository
                self.tool = tool
                self.rule = rule
            }
        }
    }

    extension Census.Query.Counts: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Lint.Count] {
            let rows: [Census.Lint.Count.Record] =
                if let repository {
                    try Census.Lint.Count.Record.of(repository: repository.underlying.lowercased()).fetch.all(connection)
                } else if let rule {
                    try Census.Lint.Count.Record.of(rule: rule).fetch.all(connection)
                } else {
                    try Census.Lint.Count.Record.fetch.all(connection)
                }
            return
                rows
                .compactMap(Census.Lint.Count.init)
                .filter { (tool == nil || $0.tool == tool) && (rule == nil || $0.rule == rule) }
                .sorted { first, second in
                    if first.repository != second.repository {
                        return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                    }
                    if first.tool != second.tool { return first.tool.rawValue < second.tool.rawValue }
                    if first.findings != second.findings { return first.findings > second.findings }
                    return first.rule.utf8.lexicographicallyPrecedes(second.rule.utf8)
                }
        }
    }
#endif
