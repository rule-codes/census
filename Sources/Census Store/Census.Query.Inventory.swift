#if Store
    public import Census
    public import Census_SQL
    public import Census_Rules
    public import ISO_9075_Call_Level_Interface
    public import SQL

    extension Census.Query {
        public struct Inventory: Sendable {
            public var rows: [Swift.String: Census.Placement.Record]

            public init(_ rows: [Census.Placement.Record]) {
                self.rows = Swift.Dictionary(rows.map { (Self.key($0), $0) }, uniquingKeysWith: { _, last in last })
            }
        }
    }

    extension Census.Query.Inventory {
        public static func key(_ row: Census.Placement.Record) -> Swift.String { "\(row.owner)/\(row.name.lowercased())" }

        public func states(as other: Self) -> Swift.Bool {
            guard rows.count == other.rows.count else { return false }
            for (key, row) in rows {
                guard let held = other.rows[key], Census.Placement(row) == Census.Placement(held) else { return false }
            }
            return true
        }
    }

    extension Census.Query.Inventory {
        public func run(
            _ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable,
            replacing before: Self
        ) throws(ISO.`9075`.Error) {
            try run(connection)
            try Census.Query.Unlinting(before.rows.keys.filter { rows[$0] == nil }.sorted()).run(connection)
        }
    }

    extension Census.Query.Inventory: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try Census.Query.Proceeding().run(connection)
            try Census.Placement.Record.removal.execute(connection)
            try Census.Query.Storing(rows.keys.sorted().compactMap { rows[$0] }).run(connection)
            try Census.Query.Stamping(from: 0).run(connection)
        }
    }
#endif
