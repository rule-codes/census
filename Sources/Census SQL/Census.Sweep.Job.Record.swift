#if SQL
    import Cardinal
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged
    public import Time

    extension Census.Sweep.Job {
        @Table("sweepJobs")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let sweep: Int
            public let name: String
            public let part: String?
            public let tested: Int?
            public let members: Int?
            public let files: Int?
            @Column("buildSeconds")
            public let build: Int?
            @Column("testSeconds")
            public let test: Int?
            public let rounds: Int?
            public let seconds: Int?
            public let queued: Time.Instant?
            public let started: Time.Instant?
            public let completed: Time.Instant?
            public let conclusion: String
            @Column("runnerSeconds")
            public let ran: Int?
            @Column("waitSeconds")
            public let waited: Int?

            public init(_ job: Census.Sweep.Job, sweep: Census.Sweep.ID) {
                self.sweep = sweep.underlying
                name = job.name
                part = job.part
                tested = job.tested.map { Int(clamping: $0) }
                members = job.members.map { Int(clamping: $0) }
                files = job.files.map { Int(clamping: $0) }
                build = job.build.map { Int(clamping: $0) }
                test = job.test.map { Int(clamping: $0) }
                rounds = job.rounds.map { Int(clamping: $0) }
                seconds = job.seconds.map { Int(clamping: $0) }
                queued = job.queued
                started = job.started
                completed = job.completed
                conclusion = job.conclusion
                ran = job.ran.map { Int(clamping: $0) }
                waited = job.waited.map { Int(clamping: $0) }
            }
        }
    }

    extension Census.Sweep.Job {
        public init(_ record: Record) {
            func cardinal(_ value: Int?) -> Cardinal? { value.flatMap { UInt(exactly: $0) }.map(Cardinal.init) }
            self.init(
                name: record.name,
                part: record.part,
                tested: cardinal(record.tested),
                members: cardinal(record.members),
                files: cardinal(record.files),
                build: cardinal(record.build),
                test: cardinal(record.test),
                rounds: cardinal(record.rounds),
                seconds: cardinal(record.seconds),
                queued: record.queued,
                started: record.started,
                completed: record.completed,
                conclusion: record.conclusion
            )
        }
    }

    extension Census.Sweep.Job.Record {
        public static var sweeps: some SQL::SQL.Statement<Int> {
            Self.order { $0.sweep }.select { $0.sweep }
        }

        public static func of(sweep: Census.Sweep.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.sweep.eq(sweep.underlying) }
        }
    }

    extension Census.Sweep.Job.Record {
        public static func spent(sweeps: some SQL::SQL.Statement<Int>) -> some SQL::SQL.Statement<(Int, Int, Int?, Int?)> {
            Self.where { $0.sweep.in(sweeps) }
                .group { $0.sweep }
                .select { ($0.sweep, $0.sweep.count(), $0.ran.sum(), $0.waited.sum()) }
        }
    }
#endif
