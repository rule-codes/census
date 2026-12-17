#if Store
    public import Cardinal
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Placing: Sendable {
            public let listing: Census.Placement.Listing

            public init(_ listing: Census.Placement.Listing) {
                self.listing = listing
            }
        }
    }

    extension Census.Query.Placing: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Cardinal {
            try Census.Query.Proceeding().run(connection)
            let before = Census.Query.Inventory(try Census.Placement.Record.fetch.all(connection))
            var held = before
            let named = Swift.Set(listing.owners.map { $0.underlying.lowercased() })
            var listed: [Swift.String: Census.Placement.Record] = [:]
            for placement in listing.placements {
                let row = Census.Placement.Record(placement, at: listing.at)
                let key = Census.Query.Inventory.key(row)
                listed[key] = placement.statement == .init() ? held.rows[key].map { row.stating($0) } ?? row : row
            }
            let gone = Swift.Set(listing.gone.map { $0.underlying.lowercased() })
            var moved: [Swift.String: Census.Placement.Record] = [:]
            for (key, row) in held.rows
            where (listing.complete && named.contains(row.owner) || gone.contains(row.owner)) && listed[key] == nil {
                moved[row.name.lowercased()] = moved[row.name.lowercased()] == nil ? row : nil
                held.rows[key] = nil
            }
            for (key, row) in listed {
                if held.rows[key] == nil, let from = moved[row.name.lowercased()], row.class == nil, row.readme == nil {
                    held.rows[key] = row.stating(from)
                } else {
                    held.rows[key] = row
                }
            }
            let count = Cardinal(Swift.UInt(listed.count))
            guard !held.states(as: before) else { return count }
            try held.run(connection, replacing: before)
            try Census.Query.Unsettling().run(connection)
            return count
        }
    }
#endif
