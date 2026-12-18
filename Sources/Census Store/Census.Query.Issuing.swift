#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Time

    extension Census.Query {
        public struct Issuing: Sendable {
            public let states: [(Census.Exception.Issue, GitHub.Issue.State)]
            public let at: Time.Instant

            public init(_ states: [(Census.Exception.Issue, GitHub.Issue.State)], at: Time.Instant) {
                self.states = states
                self.at = at
            }
        }
    }

    extension Census.Query.Issuing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Int {
            guard !states.isEmpty else { return 0 }
            let rows = states.map { Census.Exception.Issue.Record($0.0, state: $0.1, at: at) }
            return Swift.Int(clamping: try Census.Exception.Issue.Record.upsertion(rows).changed(connection))
        }
    }
#endif
