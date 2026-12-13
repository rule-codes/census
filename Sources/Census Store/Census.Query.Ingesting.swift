#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Ingesting: Sendable {
            public let reading: Census.Run.Reading

            public init(_ reading: Census.Run.Reading) {
                self.reading = reading
            }
        }
    }

    extension Census.Query.Ingesting: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            let ingestion = try Census.Query.Writing(reading, into: nil).run(connection)
            try Census.Query.Proceeding().run(connection)
            try Census.Query.Deriving(run: ingestion.run).run(connection)
            return ingestion
        }
    }
#endif
