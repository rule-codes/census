#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    import GitHub
    public import ISO_9075_Call_Level_Interface
    public import SQL
    import Tagged

    extension Census.Query {
        public struct Exceptions: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Exceptions: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Exception.Held] {
            var states: [Swift.String: GitHub.Issue.State] = [:]
            for row in try Census.Exception.Issue.Record.fetch.all(connection) {
                states[row.issue.lowercased()] = GitHub.Issue.State(rawValue: row.state)
            }
            var held: [Census.Exception.Held] = []
            for row in try Census.Placement.Record.where({ $0.exceptions.isNot(nil) }).fetch.all(connection) {
                guard let placement = Census.Placement(row) else { continue }
                let repository = Census.Repository.ID(placement.repository.description)
                for exception in placement.statement.exceptions {
                    held.append(.init(repository: repository, exception: exception, state: states[exception.issue.description.lowercased()]))
                }
            }
            return held.sorted { first, second in
                if first.repository != second.repository {
                    return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                }
                return first.exception.issue.description.utf8.lexicographicallyPrecedes(second.exception.issue.description.utf8)
            }
        }
    }
#endif
