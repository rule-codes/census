#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Stored: Sendable {
            public let rules: [Census.Rule]
            public let run: Census.Run.ID

            public init(of rules: [Census.Rule], in run: Census.Run.ID) {
                self.rules = rules
                self.run = run
            }
        }
    }

    extension Census.Query.Stored: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Finding] {
            let stored = try Census.Finding.Stored.of(run).fetch.all(connection).compactMap(Census.Finding.init)
            var byRule: [Census.Rule: [Census.Finding]] = [:]
            for finding in stored { byRule[finding.rule, default: []].append(finding) }
            var result: [Census.Finding] = []
            for rule in rules {
                if let group = byRule[rule] { result += Census.Rule.ordered(group) }
            }
            return result
        }
    }
#endif
