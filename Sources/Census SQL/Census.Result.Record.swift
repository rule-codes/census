#if SQL
    import Cardinal
    public import Census
    import Git
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Result {
        /// A result's row, unique by repository and sweep, kept 14 days. Its repository is lowercased, as GitHub
        /// compares names. Its kind, run and time are its sweep's; its detail is kept only when it is not green, and
        /// its reason is empty when it has none.
        @Table("results")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let sweep: Int
            public let repository: String
            public let head: String
            public let state: String
            public let reason: String
            public let detail: String
            public let tests: Int?
            public let testSeconds: Int?
            public let seconds: Int?

            public init(_ result: Census.Result, sweep: Census.Sweep.ID) {
                self.sweep = sweep.underlying
                repository = result.repository.underlying.lowercased()
                head = result.head.rawValue
                state = result.state.rawValue
                reason = result.reason?.rawValue ?? ""
                detail = result.state == .green ? "" : result.detail
                tests = result.tests.map { Int(clamping: $0) }
                testSeconds = result.testSeconds.map { Int(clamping: $0) }
                seconds = result.seconds.map { Int(clamping: $0) }
            }
        }
    }

    extension Census.Result {
        /// The result a row of `sweep` holds; none when the row names a head or state this build does not read.
        public init?(_ record: Record, of sweep: Census.Sweep.Held) {
            func cardinal(_ value: Int?) -> Cardinal? { value.flatMap { UInt(exactly: $0) }.map(Cardinal.init) }
            guard
                let head = Git.Object.ID(rawValue: record.head),
                let state = Census.Check.State(rawValue: record.state)
            else { return nil }
            self.init(
                repository: .init(record.repository),
                head: head,
                kind: sweep.kind,
                state: state,
                reason: Reason(rawValue: record.reason),
                detail: record.detail,
                tests: cardinal(record.tests),
                testSeconds: cardinal(record.testSeconds),
                seconds: cardinal(record.seconds),
                run: sweep.run,
                at: sweep.at
            )
        }
    }
#endif
