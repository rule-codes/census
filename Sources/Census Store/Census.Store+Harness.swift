#if Store
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    public import Tagged
    import Time

    extension Census.Store {
        /// Writes what `harness` found, in one write, and answers how many results it wrote. The result of a repository
        /// and tool replaces the one held when its run started at the same time or later, and is kept out when it
        /// started earlier, so runs may be recorded in any order. Of two results of one repository the last is kept.
        public func record(_ harness: Census.Harness) async throws(ISO.`9075`.Error) -> Swift.Int {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(harness, on: connection) }
        }

        public static func record(
            _ harness: Census.Harness,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Swift.Int {
            var rows: [Swift.String: Census.Harness.Result.Record] = [:]
            var order: [Swift.String] = []
            for row in harness.results.map(Census.Harness.Result.Record.init) {
                let key = "\(row.repository)\u{0}\(row.tool)"
                if rows.updateValue(row, forKey: key) == nil { order.append(key) }
            }
            let kept = order.compactMap { rows[$0] }
            var written = 0
            var start = kept.startIndex
            while start < kept.endIndex {
                let end = min(start + batch, kept.endIndex)
                written += try Census.Harness.Result.Record.insert(
                    values: { Swift.Array(kept[start..<end]) },
                    onConflict: { ($0.repository, $0.tool) },
                    where: { _ in return [] },
                    doUpdate: { row, excluded in
                        row.head = excluded.head
                        row.verdict = excluded.verdict
                        row.reason = excluded.reason
                        row.before = excluded.before
                        row.after = excluded.after
                        row.run = excluded.run
                        row.at = excluded.at
                    },
                    where: { row, excluded in row.at.lte(excluded.at) }
                )
                .returning { $0.tool }
                .fetch.all(connection).count
                start = end
            }
            return written
        }

        /// The latest result of the harness in each repository for each tool, of every repository or of `repository`,
        /// of every tool or of `tool`, by repository and then by tool.
        public func harness(
            repository: Census.Repository.ID? = nil,
            tool: Swift.String? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Harness.Result] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                // WHY: one row per repository and tool, a few hundred in all: filtered here rather than in SQL.
                try Census.Harness.Result.Record.fetch.all(connection)
                    .filter { row in
                        (repository.map { row.repository == $0.underlying.lowercased() } ?? true) && (tool.map { row.tool == $0 } ?? true)
                    }
                    .compactMap(Census.Harness.Result.init)
                    .sorted { first, second in
                        if first.repository != second.repository {
                            return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
                        }
                        return first.tool.utf8.lexicographicallyPrecedes(second.tool.utf8)
                    }
            }
        }
    }
#endif
