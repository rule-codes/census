#if Store
    public import Tagged
    public import Census
    public import Census_Rules
    import Census_SQL
    import Git
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Checks: Sendable {
            public let repository: Census.Repository.ID?
            public let kind: Census.Check.Kind?
            public let state: Census.Check.State?

            public init(repository: Census.Repository.ID?, kind: Census.Check.Kind?, state: Census.Check.State?) {
                self.repository = repository
                self.kind = kind
                self.state = state
            }
        }
    }

    extension Census.Query.Checks: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Check] {
            let rows = try Census.Check.Record.latest(repository: repository, kind: kind, state: state).fetch.all(connection)
            var latest: [Swift.String: Census.Check] = [:]
            for check in rows.compactMap(Census.Check.init) {
                let key = "\(check.repository.underlying)\u{0}\(check.kind.rawValue)"
                if let held = latest[key], held.head.description >= check.head.description { continue }
                latest[key] = check
            }
            let kinds = Census.Check.Kind.allCases
            return latest.values.sorted { first, second in
                if first.repository != second.repository {
                    return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                }
                return (kinds.firstIndex(of: first.kind) ?? 0) < (kinds.firstIndex(of: second.kind) ?? 0)
            }
        }
    }
#endif
