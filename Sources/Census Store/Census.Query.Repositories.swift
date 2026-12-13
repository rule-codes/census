#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Repositories: Sendable {
            public let run: Census.Run.ID?

            public init(in run: Census.Run.ID?) {
                self.run = run
            }
        }
    }

    extension Census.Query.Repositories: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> [Census.Repository.ID] {
            let latest = try Census.Run.Record.latest.fetch.one(connection).flatMap { $0 }
            guard let asked = run?.underlying ?? latest else { return [] }
            let members = Swift.Set(try Census.Run.Member.revisions(in: Census.Run.ID(asked)).fetch.all(connection))
            let revisions = try Census.Revision.Record.repositories.fetch.all(connection)
            return revisions.filter { members.contains($0.0) }.map { Census.Repository.ID($0.1) }
        }
    }
#endif
