#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Locks: Sendable {
            public let run: Census.Run.ID

            public init(of run: Census.Run.ID) {
                self.run = run
            }
        }
    }

    extension Census.Query.Locks: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Lock.Report {
            let locks = try Census.Lock.statement(of: run).fetch.all(connection).compactMap(Census.Lock.Entry.init)
            let unread = try Census.Shape.unread(of: run).fetch.all(connection).map { Census.Repository.ID($0.repository) }
            return Census.Lock.Report(locks: locks, unread: unread)
        }
    }
#endif
