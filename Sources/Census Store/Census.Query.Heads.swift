#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Heads: Sendable {
            public init() {}
        }
    }

    extension Census.Query.Heads: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
            guard let latest = try Census.Run.Record.latest.fetch.one(connection).flatMap({ $0 }) else { return [:] }
            var heads: [Census.Repository.ID: Swift.String] = [:]
            for (repository, head) in try Census.Revision.Record.heads(in: Census.Run.ID(latest)).fetch.all(connection) {
                heads[Census.Repository.ID(repository)] = head
            }
            return heads
        }
    }
#endif
