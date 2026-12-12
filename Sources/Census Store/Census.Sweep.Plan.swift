#if Store
    import Cardinal
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Sweep.Plan {
        public static func record<Database: ISO.`9075`.Database>(
            _ plan: Self,
            in database: Database
        ) async throws(ISO.`9075`.Error) {
            let run = plan.run
            let plans = Census.Sweep.Plan.Record.where { $0.run.eq(run) }.delete()
            let parts = Census.Sweep.Plan.Part.Record.where { $0.run.eq(run) }.delete()
            let repositories = Census.Sweep.Plan.Part.Repository.where { $0.run.eq(run) }.delete()
            let planned = [Census.Sweep.Plan.Record(plan)]
            let parted = plan.parts.enumerated().map { position, part in
                Census.Sweep.Plan.Part.Record(part, of: run, at: Cardinal(UInt(position)))
            }
            let tested = plan.parts.enumerated().flatMap { position, part in
                part.repositories.enumerated().map { place, repository in
                    Census.Sweep.Plan.Part.Repository(repository, of: run, in: Cardinal(UInt(position)), at: Cardinal(UInt(place)))
                }
            }
            try await database.write { connection throws(ISO.`9075`.Error) in
                try plans.execute(connection)
                try parts.execute(connection)
                try repositories.execute(connection)
                try Census.Store<Database>.insert(planned, on: connection)
                try Census.Store<Database>.insert(parted, on: connection)
                try Census.Store<Database>.insert(tested, on: connection)
            }
        }

        public static func running<Database: ISO.`9075`.Database>(
            since: Time.Instant,
            in database: Database
        ) async throws(ISO.`9075`.Error) -> [Self] {
            let planned = Census.Sweep.Plan.Record.where { $0.started.gt(since) }
            let runs = Census.Sweep.Plan.Record.where { $0.started.gt(since) }.select { $0.run }
            let swept = Census.Sweep.Record.where { $0.run.in(runs) }.select { $0.run }
            let parts = Census.Sweep.Plan.Part.Record.where { $0.run.in(runs) }
            let repositories = Census.Sweep.Plan.Part.Repository.where { $0.run.in(runs) }
            let read = try await database.read { connection throws(ISO.`9075`.Error) in
                (
                    plans: try planned.fetch.all(connection),
                    swept: try swept.fetch.all(connection),
                    parts: try parts.fetch.all(connection),
                    repositories: try repositories.fetch.all(connection)
                )
            }
            return Self.assembled(plans: read.plans, swept: Swift.Set(read.swept), parts: read.parts, repositories: read.repositories)
        }

        static func assembled(
            plans: [Census.Sweep.Plan.Record],
            swept: Swift.Set<Swift.String>,
            parts: [Census.Sweep.Plan.Part.Record],
            repositories: [Census.Sweep.Plan.Part.Repository]
        ) -> [Self] {
            plans
                .filter { !swept.contains($0.run) }
                .compactMap { row in
                    guard let kind = Census.Check.Kind.allCases.first(where: { $0.description == row.kind }) else { return nil }
                    let tested = repositories.filter { $0.run == row.run }.sorted { $0.place < $1.place }
                    return Self(
                        kind: kind,
                        run: row.run,
                        started: row.started,
                        parts: parts.filter { $0.run == row.run }.sorted { $0.position < $1.position }.map { part in
                            .init(id: part.part, repositories: tested.filter { $0.position == part.position }.map { Census.Repository.ID($0.repository) })
                        }
                    )
                }
                .sorted { $0.started.seconds != $1.started.seconds ? $0.started.seconds > $1.started.seconds : $0.run > $1.run }
        }
    }
#endif
