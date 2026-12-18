#if Store
    public import Census
    public import Census_Rules
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    import Cardinal
    public import Tagged

    extension Census.Query {
        public struct Carrying: Sendable {
            public let reading: Census.Run.Reading
            public let carried: Census.Run.ID?
            public let fleet: Swift.Set<Census.Repository.ID>?
            public let deriving: Swift.Bool

            public init(
                _ reading: Census.Run.Reading,
                carrying carried: Census.Run.ID?,
                within fleet: Swift.Set<Census.Repository.ID>? = nil,
                deriving: Swift.Bool = true
            ) {
                self.reading = reading
                self.carried = carried
                self.fleet = fleet
                self.deriving = deriving
            }
        }
    }

    extension Census.Query.Carrying: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            let latest = try Census.Run.Record.latest.fetch.one(connection).flatMap { $0 }
            let carried = self.carried?.underlying ?? latest
            let ingestion = try Census.Query.Writing(reading, into: nil).run(connection)
            guard let carried else {
                try Census.Query.Proceeding().run(connection)
                if deriving { try Census.Query.Deriving(run: ingestion.run).run(connection) }
                return ingestion
            }
            try Census.Query.Proceeding().run(connection)
            let joining = try Census.Run.Member.carried(from: Census.Run.ID(carried), into: ingestion.run).fetch.all(connection)
            try Census.Query.Storing(joining.map { Census.Run.Member(run: ingestion.run, carrying: $0) }).run(connection)
            if let fleet {
                let kept = Swift.Set(fleet.map { $0.underlying.lowercased() })
                let read = Swift.Set(reading.revisions.map { $0.revision.repository.id.underlying.lowercased() })
                try Census.Query.Proceeding().run(connection)
                let staying = Swift.Array(read.union(kept))
                let leaving = try Census.Run.Member.owned(in: ingestion.run, leaving: staying).fetch.all(connection)
                try Census.Query.Leaving(ingestion.run, repositories: leaving).run(connection)
            }
            try Census.Query.Proceeding().run(connection)
            if deriving { try Census.Query.Deriving(run: ingestion.run).run(connection) }
            let held = try Census.Run.Member.of(ingestion.run).fetch.count(connection)
            let known = Swift.max(0, Swift.Int(clamping: held) - Swift.Int(clamping: ingestion.stored))
            return .init(run: ingestion.run, stored: ingestion.stored, known: Cardinal(Swift.UInt(known)))
        }
    }
#endif
