#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Structure: Sendable {
            public let run: Census.Run.ID

            public init(of run: Census.Run.ID) {
                self.run = run
            }
        }
    }

    extension Census.Query.Structure: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Graph {
            .init(
                nodes: try Census.Graph.nodes(of: run).fetch.all(connection).compactMap(Census.Node.init),
                edges: try Census.Graph.edges(of: run).fetch.all(connection).map(Census.Edge.init),
                candidates: []
            )
        }
    }
#endif
