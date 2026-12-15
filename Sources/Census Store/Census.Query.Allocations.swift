#if Store
    public import Census
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged
    public import Census_Rules
    import Census_SQL

    extension Census.Query {
        public struct Allocations: Sendable {
            public let repository: Census.Repository.ID?

            public init(repository: Census.Repository.ID? = nil) {
                self.repository = repository
            }
        }
    }

    extension Census.Query.Allocations: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Allocations {
            let name = repository?.underlying.lowercased()
            let countRows: [Census.Allocation.Count.Record]
            let uncountedRows: [Census.Allocation.Uncounted.Record]
            let hopRows: [Census.Hop.Count.Record]
            let hiddenRows: [Census.Hidden.Count.Record]
            let entryRows: [Census.Hidden.Entry.Record]
            if let name {
                countRows = try Census.Allocation.Count.Record.of(name).fetch.all(connection)
                uncountedRows = try Census.Allocation.Uncounted.Record.of(name).fetch.all(connection)
                hopRows = try Census.Hop.Count.Record.of(name).fetch.all(connection)
                hiddenRows = try Census.Hidden.Count.Record.of(name).fetch.all(connection)
                entryRows = try Census.Hidden.Entry.Record.of(name).fetch.all(connection)
            } else {
                countRows = try Census.Allocation.Count.Record.fetch.all(connection)
                uncountedRows = try Census.Allocation.Uncounted.Record.fetch.all(connection)
                hopRows = try Census.Hop.Count.Record.fetch.all(connection)
                hiddenRows = try Census.Hidden.Count.Record.fetch.all(connection)
                entryRows = []
            }
            let counts = countRows.compactMap(Census.Allocation.Count.init)
            let uncounted = uncountedRows.compactMap(Census.Allocation.Uncounted.init)
            func precedes(_ first: [Swift.String], _ second: [Swift.String]) -> Swift.Bool {
                for (a, b) in zip(first, second) where a != b { return a.utf8.lexicographicallyPrecedes(b.utf8) }
                return false
            }
            return Census.Allocations(
                counts: counts.sorted { precedes([$0.repository.underlying, $0.target, $0.call], [$1.repository.underlying, $1.target, $1.call]) },
                uncounted: uncounted.sorted {
                    precedes([$0.repository.underlying, $0.reason, $0.target, $0.declaration], [$1.repository.underlying, $1.reason, $1.target, $1.declaration])
                },
                hops: hopRows.compactMap(Census.Hop.Count.init).sorted { $0.repository.underlying.utf8.lexicographicallyPrecedes($1.repository.underlying.utf8) },
                hidden: hiddenRows.compactMap(Census.Hidden.Count.init).sorted {
                    $0.repository.underlying.utf8.lexicographicallyPrecedes($1.repository.underlying.utf8)
                },
                entries: entryRows.compactMap(Census.Hidden.Entry.init).sorted {
                    precedes([$0.lines.first ?? "", $0.function], [$1.lines.first ?? "", $1.function])
                }
            )
        }
    }
#endif
