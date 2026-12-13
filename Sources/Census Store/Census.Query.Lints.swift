#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    import Git
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Lints: Sendable {
            public let repository: Census.Repository.ID?
            public let tool: Census.Lint.Tool?

            public init(repository: Census.Repository.ID?, tool: Census.Lint.Tool?) {
                self.repository = repository
                self.tool = tool
            }
        }
    }

    extension Census.Query.Lints: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Lint] {
            let rows = try Census.Lint.Record.latest(repository: repository, tool: tool).fetch.all(connection)
            var latest: [Swift.String: Census.Lint] = [:]
            for count in rows.compactMap(Census.Lint.init) {
                let key = "\(count.repository.underlying)\u{0}\(count.tool.rawValue)"
                if let held = latest[key], held.head.description >= count.head.description { continue }
                latest[key] = count
            }
            let tools = Census.Lint.Tool.allCases
            return latest.values.sorted { first, second in
                if first.repository != second.repository {
                    return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                }
                return (tools.firstIndex(of: first.tool) ?? 0) < (tools.firstIndex(of: second.tool) ?? 0)
            }
        }
    }
#endif
