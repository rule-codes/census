#if Schema
    import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import Time

    extension Census_Schema {
        enum Version37 {}
    }

    extension Census_Schema.Version37 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "sweepJobs" ADD COLUMN "runnerSeconds" INTEGER"#, as: Void.self),
                #sql(#"ALTER TABLE "sweepJobs" ADD COLUMN "waitSeconds" INTEGER"#, as: Void.self),
            ]
        }

        static func fill(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) {
            for row in try Timed.all.fetch.all(connection) {
                if let started = row.started, let completed = row.completed, completed.seconds >= started.seconds {
                    let seconds: Int? = Int(clamping: completed.seconds - started.seconds)
                    try Timed.where { $0.started.eq(started) && $0.completed.eq(completed) }
                        .update { $0.ran = #bind(seconds) }
                        .execute(connection)
                }
                if let queued = row.queued, let started = row.started, started.seconds >= queued.seconds {
                    let seconds: Int? = Int(clamping: started.seconds - queued.seconds)
                    try Timed.where { $0.queued.eq(queued) && $0.started.eq(started) }
                        .update { $0.waited = #bind(seconds) }
                        .execute(connection)
                }
            }
        }
    }
#endif
