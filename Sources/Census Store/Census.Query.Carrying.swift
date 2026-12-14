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
            var present: Swift.Set<Swift.String> = []
            for (_, repository) in try Census.Run.Member.owned(in: ingestion.run).fetch.all(connection) {
                present.insert(repository.lowercased())
            }
            var repositories: [Swift.Int: Swift.String] = [:]
            for (revision, repository) in try Census.Run.Member.owned(in: Census.Run.ID(carried)).fetch.all(connection) {
                repositories[revision] = repository.lowercased()
            }
            let joining = try Census.Run.Member.of(Census.Run.ID(carried)).fetch.all(connection).filter { member in
                guard let repository = repositories[member.revision] else { return false }
                return !present.contains(repository)
            }
            try Census.Query.Storing(joining.map { Census.Run.Member(run: ingestion.run, carrying: $0) }).run(connection)
            if let fleet {
                let kept = Swift.Set(fleet.map { $0.underlying.lowercased() })
                let read = Swift.Set(reading.revisions.map { $0.revision.repository.id.underlying.lowercased() })
                try Census.Query.Proceeding().run(connection)
                let members = try Census.Run.Member.owned(in: ingestion.run).fetch.all(connection)
                let leaving = members.filter {
                    let repository = $0.1.lowercased()
                    return !read.contains(repository) && !kept.contains(repository)
                }
                try Census.Query.Leaving(ingestion.run, repositories: leaving.map(\.1)).run(connection)
            }
            try Census.Query.Proceeding().run(connection)
            if deriving { try Census.Query.Deriving(run: ingestion.run).run(connection) }
            let held = try Census.Run.Member.of(ingestion.run).fetch.count(connection)
            let known = Swift.max(0, Swift.Int(clamping: held) - Swift.Int(clamping: ingestion.stored))
            return .init(run: ingestion.run, stored: ingestion.stored, known: Cardinal(Swift.UInt(known)))
        }
    }
#endif
