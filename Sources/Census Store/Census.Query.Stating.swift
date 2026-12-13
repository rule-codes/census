#if Store
    public import Cardinal
    public import Census
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Time
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Stating: Sendable {
            public let statements: [(GitHub.Repository.Slug, Census.Repository.Statement)]
            public let placements: [Census.Placement]
            public let at: Time.Instant

            public init(_ statements: [(GitHub.Repository.Slug, Census.Repository.Statement)], placing placements: [Census.Placement] = [], at: Time.Instant) {
                self.statements = statements
                self.placements = placements
                self.at = at
            }
        }
    }

    extension Census.Query.Stating: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try Census.Query.Proceeding().run(connection)
            var held = Census.Query.Inventory(try Census.Placement.Record.fetch.all(connection))
            let placing = Swift.Dictionary(
                placements.map { (Census.Query.Inventory.key(Census.Placement.Record($0, at: at)), $0) },
                uniquingKeysWith: { _, last in last }
            )
            var unplaced: [Swift.String] = []
            for (repository, statement) in statements {
                let key = "\(repository.owner.underlying.lowercased())/\(repository.name.underlying.lowercased())"
                let base: Census.Placement
                if let row = held.rows[key], let placement = Census.Placement(row) {
                    base = placing[key] ?? placement
                } else if let placement = placing[key] {
                    base = placement
                } else {
                    unplaced.append(repository.description)
                    continue
                }
                held.rows[key] = Census.Placement.Record(
                    Census.Placement(
                        repository: base.repository,
                        visibility: base.visibility,
                        archived: base.archived,
                        description: base.description,
                        statement: statement
                    ),
                    at: held.rows[key]?.at ?? at
                )
            }
            guard unplaced.isEmpty else { return .failure(.init(unplaced: unplaced)) }
            try held.run(connection)
            for repository in statements.filter({ $0.1.class == nil }).map(\.0) {
                try Census.Query.Proceeding().run(connection)
                try Census.Revision.Record.unclassing(repository.description).execute(connection)
            }
            try Census.Query.Refreshing().run(connection)
            return .success(Cardinal(Swift.UInt(statements.count)))
        }
    }
#endif
