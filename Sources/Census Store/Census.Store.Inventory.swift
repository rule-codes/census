#if Store
    import Cardinal
    import Census
    import Census_Rules
    import Census_SQL
    import Census_Schema
    import Git
    import GitHub
    import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import SQL_Migrations
    import Tagged
    import Time

    extension Census.Store {
        struct Inventory {
            var rows: [Swift.String: Census.Placement.Record]

            init(_ rows: [Census.Placement.Record]) {
                self.rows = Swift.Dictionary(rows.map { (Self.key($0), $0) }, uniquingKeysWith: { _, last in last })
            }
        }
    }

    extension Census.Store.Inventory {
        static func key(_ row: Census.Placement.Record) -> Swift.String { "\(row.owner)/\(row.name.lowercased())" }

        func write(on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            try Census.Store<Database>.proceed()
            try #sql("DELETE FROM \(Census.Placement.Record.self)", as: Void.self).execute(connection)
            try Census.Store<Database>.insert(rows.keys.sorted().compactMap { rows[$0] }, on: connection)
            try Census.Store<Database>.stamp(from: 0, on: connection)
        }
    }
#endif
