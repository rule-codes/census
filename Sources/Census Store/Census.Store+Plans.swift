#if Store
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Store {
        public func record(_ plan: Census.Sweep.Plan) async throws(ISO.`9075`.Error) {
            try await database.write { connection throws(ISO.`9075`.Error) in try Self.record(plan, on: connection) }
        }

        public static func record(
            _ plan: Census.Sweep.Plan,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            try #sql(
                """
                DELETE FROM \(Census.Sweep.Plan.Record.self) WHERE "run" = \(bind: plan.run)
                """,
                as: Void.self
            )
            .execute(connection)
            try #sql(
                """
                DELETE FROM \(Census.Sweep.Plan.Part.Record.self) WHERE "run" = \(bind: plan.run)
                """,
                as: Void.self
            )
            .execute(connection)
            try #sql(
                """
                DELETE FROM \(Census.Sweep.Plan.Part.Repository.self) WHERE "run" = \(bind: plan.run)
                """,
                as: Void.self
            )
            .execute(connection)
            try insert([Census.Sweep.Plan.Record(plan)], on: connection)
            try insert(
                plan.parts.enumerated().map { position, part in
                    Census.Sweep.Plan.Part.Record(run: plan.run, position: position, part: part.id)
                },
                on: connection
            )
            try insert(
                plan.parts.enumerated().flatMap { position, part in
                    part.repositories.enumerated().map { place, repository in
                        Census.Sweep.Plan.Part.Repository(run: plan.run, position: position, place: place, repository: repository.underlying)
                    }
                },
                on: connection
            )
        }

        public func plans(since: Time.Instant) async throws(ISO.`9075`.Error) -> [Census.Sweep.Plan] {
            try await database.read { connection throws(ISO.`9075`.Error) in try Self.plans(since: since, on: connection) }
        }

        public static func plans(
            since: Time.Instant,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> [Census.Sweep.Plan] {
            let swept = Swift.Set(try Census.Sweep.Record.select { $0.run }.fetch.all(connection))
            let rows = try Census.Sweep.Plan.Record.where { $0.started.gt(since) }.fetch.all(connection).filter { !swept.contains($0.run) }
            var plans: [Census.Sweep.Plan] = []
            for row in rows {
                guard let kind = Census.Check.Kind.allCases.first(where: { $0.description == row.kind }) else { continue }
                let run = row.run
                let parts = try Census.Sweep.Plan.Part.Record.where { $0.run.eq(run) }.fetch.all(connection).sorted { $0.position < $1.position }
                let repositories = try Census.Sweep.Plan.Part.Repository.where { $0.run.eq(run) }.fetch.all(connection).sorted { $0.place < $1.place }
                plans.append(
                    .init(
                        kind: kind,
                        run: run,
                        started: row.started,
                        parts: parts.map { part in
                            .init(
                                id: part.part,
                                repositories: repositories.filter { $0.position == part.position }.map { Census.Repository.ID($0.repository) }
                            )
                        }
                    )
                )
            }
            return plans.sorted { $0.started.seconds != $1.started.seconds ? $0.started.seconds > $1.started.seconds : $0.run > $1.run }
        }
    }
#endif
