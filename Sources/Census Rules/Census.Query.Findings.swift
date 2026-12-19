#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Findings: Sendable {
            public let rules: [Census.Rule]
            public let run: Census.Run.ID
            public let graph: Census.Graph?

            public init(of rules: [Census.Rule], in run: Census.Run.ID, graph: Census.Graph? = nil) {
                self.rules = rules
                self.run = run
                self.graph = graph
            }
        }
    }

    extension Census.Query.Findings: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Finding] {
            var findings: [Census.Finding] = []
            var graph: Census.Graph? = self.graph
            var traits: Census.Traits?
            for rule in rules {
                if let statement = Census.Rule.statement(for: rule, in: run) {
                    findings += Census.Rule.ordered(try statement.fetch.all(connection).compactMap(Census.Finding.init))
                } else if [.unnamedTrait, .unneededTrait, .untraitedPartialDependency, .unconditionedTraitDependency].contains(rule) {
                    let read = if let traits { traits } else { try Census.Query.Traits(of: run).run(connection) }
                    traits = read
                    findings += Census.Rule.ordered(read.findings(of: rule))
                } else {
                    let read = if let graph { graph } else { try Census.Query.Graph(of: run).run(connection) }
                    graph = read
                    if rule == .lowerNamespace {
                        let nestings = try Census.Graph.nestings(of: run).fetch.all(connection).map(Census.Nesting.init)
                        findings += Census.Rule.ordered(.init(lowering: nestings, in: read))
                    } else {
                        findings += Census.Rule.ordered(read.findings(of: rule))
                    }
                }
            }
            return findings
        }
    }
#endif
