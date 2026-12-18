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
            public let changes: [(GitHub.Repository.Slug, Census.Repository.Statement.Change)]
            public let placements: [Census.Placement]
            public let renames: [Census.Placement.Rename]
            public let at: Time.Instant

            public init(
                _ changes: [(GitHub.Repository.Slug, Census.Repository.Statement.Change)],
                placing placements: [Census.Placement] = [],
                renaming renames: [Census.Placement.Rename] = [],
                at: Time.Instant
            ) {
                self.changes = changes
                self.placements = placements
                self.renames = renames
                self.at = at
            }
        }
    }

    extension Census.Query.Stating {
        public init(
            _ statements: [(GitHub.Repository.Slug, Census.Repository.Statement)],
            placing placements: [Census.Placement] = [],
            renaming renames: [Census.Placement.Rename] = [],
            at: Time.Instant
        ) {
            self.init(statements.map { ($0.0, .init($0.1)) }, placing: placements, renaming: renames, at: at)
        }

        static func key(_ repository: GitHub.Repository.Slug) -> Swift.String {
            "\(repository.owner.underlying.lowercased())/\(repository.name.underlying.lowercased())"
        }
    }

    extension Census.Query.Stating: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try Census.Query.Proceeding().run(connection)
            let before = Census.Query.Inventory(try Census.Placement.Record.fetch.all(connection))
            var held = before
            let placing = Swift.Dictionary(
                placements.map { (Census.Query.Inventory.key(Census.Placement.Record($0, at: at)), $0) },
                uniquingKeysWith: { _, last in last }
            )
            for rename in renames {
                let former = Self.key(rename.former)
                let key = Self.key(rename.repository)
                guard former != key, let row = held.rows[former], let placement = Census.Placement(row) else { continue }
                held.rows[former] = nil
                var renamed = placement.statement
                for name in [rename.former.description] + placement.statement.former where !renamed.former.contains(name) {
                    renamed.former.append(name)
                }
                guard held.rows[key] == nil else { continue }
                held.rows[key] = Census.Placement.Record(
                    Census.Placement(
                        repository: rename.repository,
                        visibility: placement.visibility,
                        archived: placement.archived,
                        description: placement.description,
                        statement: renamed
                    ),
                    at: row.at
                )
            }
            var unplaced: [Swift.String] = []
            var unclassed: [GitHub.Repository.Slug] = []
            for (repository, change) in changes {
                let key = Self.key(repository)
                let base: Census.Placement
                var stated = Census.Repository.Statement()
                if let row = held.rows[key], let placement = Census.Placement(row) {
                    base = placing[key] ?? placement
                    stated = placement.statement
                } else if let placement = placing[key] {
                    base = placement
                } else {
                    unplaced.append(repository.description)
                    continue
                }
                var statement = Census.Repository.Statement(stated, changing: change)
                statement.exceptions = statement.exceptions.map { exception in
                    if exception.at != nil { return exception }
                    let held = stated.exceptions.first { $0.kind == exception.kind && $0.issue == exception.issue && $0.who == exception.who }
                    return exception.at(held?.at ?? at)
                }
                if statement.class == nil { unclassed.append(repository) }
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
            let count = Cardinal(Swift.UInt(changes.count))
            guard !held.states(as: before) else { return .success(count) }
            try held.run(connection, replacing: before)
            for repository in unclassed {
                try Census.Query.Proceeding().run(connection)
                try Census.Revision.Record.unclassing(repository.description).execute(connection)
            }
            try Census.Query.Unsettling().run(connection)
            return .success(count)
        }
    }
#endif
