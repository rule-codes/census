#if Schema
    import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import Time

    extension Census_Schema.Version37 {

        @Table("sweepJobs")
        struct Timed: SQL.Table {
            let queued: Time.Instant?
            let started: Time.Instant?
            let completed: Time.Instant?
            @Column("runnerSeconds")
            var ran: Int?
            @Column("waitSeconds")
            var waited: Int?
        }
    }
#endif
