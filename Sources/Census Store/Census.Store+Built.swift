#if Store
    public import Cardinal
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros

    extension Census.Store {
        public func built(kind: Census.Check.Kind, limit: Cardinal = 60) async throws(ISO.`9075`.Error) -> [Census.Sweep.Built] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let sweeps = try Census.Sweep.Record.where { $0.kind.eq(kind.rawValue) }.fetch.all(connection)
                    .compactMap(Census.Sweep.Held.init)
                    .sorted { $0.id.underlying > $1.id.underlying }
                    .prefix(Swift.Int(clamping: limit))
                var built: [Census.Sweep.Built] = []
                for sweep in sweeps {
                    let rows = try Census.Result.Record.where { $0.sweep.eq(sweep.id.underlying) }.fetch.all(connection)
                    built.append(.init(sweep: sweep, results: rows.compactMap { Census.Result($0, of: sweep) }))
                }
                return built
            }
        }
    }
#endif
