#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Joining: Sendable {
            public let reading: Census.Run.Reading
            public let joining: Census.Run.Joining
            public let fleet: Swift.Set<Census.Repository.ID>?

            public init(_ reading: Census.Run.Reading, joining: Census.Run.Joining, within fleet: Swift.Set<Census.Repository.ID>? = nil) {
                self.reading = reading
                self.joining = joining
                self.fleet = fleet
            }
        }
    }

    extension Census.Query.Joining: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            if joining == .latest, let last = try Census.Run.Record.latest.fetch.one(connection).flatMap({ $0 }),
                let latest = try Census.Run.Record.identified(Census.Run.ID(last)).fetch.one(connection),
                latest.name == reading.name
            {
                let run = Census.Run.ID(latest.id)
                let ingestion = try Census.Query.Writing(reading, into: run).run(connection)
                try Census.Query.Proceeding().run(connection)
                try Census.Run.Derived.removal(of: run).execute(connection)
                return ingestion
            }
            return try Census.Query.Carrying(reading, carrying: nil, within: fleet, deriving: false).run(connection)
        }
    }
#endif
