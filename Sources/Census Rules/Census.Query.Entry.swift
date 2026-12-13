#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Entry: Sendable {
            public let repository: Census.Repository.ID
            public let run: Census.Run.ID

            public init(of repository: Census.Repository.ID, in run: Census.Run.ID) {
                self.repository = repository
                self.run = run
            }
        }
    }

    extension Census.Query.Entry: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Catalogue.Entry? {
            try Census.Catalogue.Record.entry(of: repository, in: run).fetch.one(connection).flatMap(Census.Catalogue.Entry.init)
        }
    }
#endif
