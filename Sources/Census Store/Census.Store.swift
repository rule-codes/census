#if Store
    public import Cardinal
    public import Census
    import Census_Rules
    import Census_Schema
    import Census_SQL
    import Git
    public import GitHub
    public import ISO_9075_Call_Level_Interface
    public import SQL
    import SQL_Macros
    public import SQL_Migrations
    public import Tagged
    public import Time

    extension Census {
        @frozen public struct Store<Database: ISO.`9075`.Database>: Sendable {
            public let database: Database

            public init(_ database: Database) {
                self.database = database
            }
        }
    }

    extension Census.Store {
        static var batch: Int { 500 }

        public func install() async throws(SQL.Migrator<Database>.Error) {
            try await Self.install(self)
        }

        public func ingest(_ reading: Census.Run.Reading) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await Self.write(self, Census.Query.Ingesting(reading))
        }

        public func runs() async throws(ISO.`9075`.Error) -> [Census.Run] {
            try await Self.read(self, Census.Query.Runs())
        }

        public func newest() async throws(ISO.`9075`.Error) -> Census.Run? {
            try await Self.read(self, Census.Query.Newest())
        }

        public func tally() async throws(ISO.`9075`.Error) -> Census.Tally {
            try await Self.read(self, Census.Query.Tally())
        }

        public func prune(keeping count: Cardinal, holding revisions: Cardinal) async throws(ISO.`9075`.Error) {
            try await Self.write(self, Census.Query.Trimming(keeping: count, holding: revisions))
        }

        public func ingest(
            _ reading: Census.Run.Reading,
            carrying run: Census.Run.ID?,
            within fleet: Swift.Set<Census.Repository.ID>? = nil
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await Self.write(self, Census.Query.Carrying(reading, carrying: run, within: fleet))
        }

        public func ingest(
            _ reading: Census.Run.Reading,
            joining: Census.Run.Joining,
            within fleet: Swift.Set<Census.Repository.ID>? = nil
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await Self.write(self, Census.Query.Joining(reading, joining: joining, within: fleet))
        }

        public func heads() async throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
            try await Self.read(self, Census.Query.Heads())
        }

        public func repositories(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Repository.ID] {
            try await Self.read(self, Census.Query.Repositories(in: run))
        }
    }

    extension Census.Store {
        static func install(_ store: Self) async throws(SQL.Migrator<Database>.Error) {
            try await Census_Schema::Census_Schema.migrator(for: Database.self).migrate(store.database)
        }

        static func read<Transaction: SQL::SQL.Transaction>(
            _ store: Self,
            _ transaction: Transaction
        ) async throws(ISO.`9075`.Error) -> Transaction.Value where Transaction.Failure == ISO.`9075`.Error {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> Transaction.Value in try transaction.run(connection) }
        }

        static func write<Transaction: SQL::SQL.Transaction>(
            _ store: Self,
            _ transaction: Transaction
        ) async throws(ISO.`9075`.Error) -> Transaction.Value where Transaction.Failure == ISO.`9075`.Error {
            try await store.database.write { connection throws(ISO.`9075`.Error) -> Transaction.Value in try transaction.run(connection) }
        }
    }

    extension Census.Store {
        public func checks(
            repository: Census.Repository.ID? = nil,
            kind: Census.Check.Kind? = nil,
            state: Census.Check.State? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Check] {
            try await Self.checks(self, repository: repository, kind: kind, state: state)
        }

        public func lint(
            repository: Census.Repository.ID? = nil,
            tool: Census.Lint.Tool? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Lint] {
            try await Self.lint(self, repository: repository, tool: tool)
        }

        public func record(_ interface: Census.Interface) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.record(self, interface)
        }

        public func interface(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Interface? {
            try await Self.interface(self, repository: repository)
        }

        public func record(_ harness: Census.Harness) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.record(self, harness)
        }

        public func harness(
            repository: Census.Repository.ID? = nil,
            tool: Swift.String? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Harness.Result] {
            try await Self.harness(self, repository: repository, tool: tool)
        }

        public func loosenings(
            repository: Census.Repository.ID? = nil,
            limit: Cardinal = Census.Loosening.listed
        ) async throws(ISO.`9075`.Error) -> [Census.Loosening] {
            try await Self.loosenings(self, repository: repository, limit: limit)
        }

        public func record(_ sweep: Census.Sweep) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await Self.record(self, Census.Query.Sweeping(sweep, sweeps: Kept.sweeps, summaries: Kept.summaries))
        }

        public func record(
            _ header: Census.Sweep.Header,
            parts: @escaping @Sendable (_ each: (Census.Sweep.Part) throws(ISO.`9075`.Error) -> Void) throws(ISO.`9075`.Error) -> Void
        ) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await Self.record(self, Census.Query.Sweeping(header, sweeps: Kept.sweeps, summaries: Kept.summaries, parts: parts))
        }

        public func sweeps(
            kind: Census.Check.Kind? = nil,
            sweep: Census.Sweep.ID? = nil,
            limit: Cardinal = 60
        ) async throws(ISO.`9075`.Error) -> [Census.Sweep.Held] {
            try await Self.sweeps(self, kind: kind, sweep: sweep, limit: limit)
        }

        public func results(
            repository: Census.Repository.ID,
            kind: Census.Check.Kind? = nil,
            limit: Cardinal? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Result] {
            try await Self.results(self, repository: repository, kind: kind, limit: limit)
        }

        public func signals(repository: Census.Repository.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Signal.Found] {
            try await Self.signals(self, repository: repository)
        }

        public func days(
            repository: Census.Repository.ID,
            kind: Census.Check.Kind? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Result.Day] {
            try await Self.days(self, repository: repository, kind: kind)
        }

        public func counts(
            repository: Census.Repository.ID? = nil,
            tool: Census.Lint.Tool? = nil,
            rule: Swift.String? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Lint.Count] {
            try await Self.counts(self, repository: repository, tool: tool, rule: rule)
        }
    }

    extension Census.Store {
        static func checks(
            _ store: Self,
            repository: Census.Repository.ID?,
            kind: Census.Check.Kind?,
            state: Census.Check.State?
        ) async throws(ISO.`9075`.Error) -> [Census.Check] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Check] in
                try Census.Query.Checks(repository: repository, kind: kind, state: state).run(connection)
            }
        }

        static func lint(
            _ store: Self,
            repository: Census.Repository.ID?,
            tool: Census.Lint.Tool?
        ) async throws(ISO.`9075`.Error) -> [Census.Lint] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Lint] in
                try Census.Query.Lints(repository: repository, tool: tool).run(connection)
            }
        }

        static func record(_ store: Self, _ interface: Census.Interface) async throws(ISO.`9075`.Error) -> Cardinal {
            try await store.database.write { connection throws(ISO.`9075`.Error) -> Cardinal in
                try Census.Query.Interfacing(interface).run(connection)
            }
        }

        static func interface(_ store: Self, repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Interface? {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> Census.Interface? in
                try Census.Query.Interface(repository: repository).run(connection)
            }
        }

        static func record(_ store: Self, _ harness: Census.Harness) async throws(ISO.`9075`.Error) -> Cardinal {
            try await store.database.write { connection throws(ISO.`9075`.Error) -> Cardinal in
                try Census.Query.Harnessing(harness).run(connection)
            }
        }

        static func harness(
            _ store: Self,
            repository: Census.Repository.ID?,
            tool: Swift.String?
        ) async throws(ISO.`9075`.Error) -> [Census.Harness.Result] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Harness.Result] in
                try Census.Query.Harness(repository: repository, tool: tool).run(connection)
            }
        }

        static func loosenings(
            _ store: Self,
            repository: Census.Repository.ID?,
            limit: Cardinal
        ) async throws(ISO.`9075`.Error) -> [Census.Loosening] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Loosening] in
                try Census.Query.Loosenings(repository: repository, limit: limit).run(connection)
            }
        }

        static func record(_ store: Self, _ sweeping: Census.Query.Sweeping) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await store.database.write { connection throws(ISO.`9075`.Error) -> Census.Sweep.Recorded in
                try sweeping.run(connection)
            }
        }

        static func sweeps(
            _ store: Self,
            kind: Census.Check.Kind?,
            sweep: Census.Sweep.ID?,
            limit: Cardinal
        ) async throws(ISO.`9075`.Error) -> [Census.Sweep.Held] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Sweep.Held] in
                try Census.Query.Sweeps(kind: kind, sweep: sweep, limit: limit).run(connection)
            }
        }

        static func results(
            _ store: Self,
            repository: Census.Repository.ID,
            kind: Census.Check.Kind?,
            limit: Cardinal?
        ) async throws(ISO.`9075`.Error) -> [Census.Result] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Result] in
                try Census.Query.Results(repository: repository, kind: kind, limit: limit).run(connection)
            }
        }

        static func signals(_ store: Self, repository: Census.Repository.ID?) async throws(ISO.`9075`.Error) -> [Census.Signal.Found] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Signal.Found] in
                try Census.Query.Signals(repository: repository).run(connection)
            }
        }

        static func days(
            _ store: Self,
            repository: Census.Repository.ID,
            kind: Census.Check.Kind?
        ) async throws(ISO.`9075`.Error) -> [Census.Result.Day] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Result.Day] in
                try Census.Query.Days(repository: repository, kind: kind).run(connection)
            }
        }

        static func counts(
            _ store: Self,
            repository: Census.Repository.ID?,
            tool: Census.Lint.Tool?,
            rule: Swift.String?
        ) async throws(ISO.`9075`.Error) -> [Census.Lint.Count] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Lint.Count] in
                try Census.Query.Counts(repository: repository, tool: tool, rule: rule).run(connection)
            }
        }
    }

    extension Census.Store {
        public func place(_ listing: Census.Placement.Listing) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.write(self, Census.Query.Placing(listing))
        }

        public func derive() async throws(ISO.`9075`.Error) -> Census.Run.ID? {
            try await Self.write(self, Census.Query.Settling())
        }

        public func judge(_ verdicts: [Census.Verdict], at: Time.Instant) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.write(self, Census.Query.Judging(verdicts, at: at))
        }

        public func state(
            _ changes: [(GitHub.Repository.Slug, Census.Repository.Statement.Change)],
            placing placements: [Census.Placement] = [],
            renaming renames: [Census.Placement.Rename] = [],
            at: Time.Instant
        ) async throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try await Self.write(self, Census.Query.Stating(changes, placing: placements, renaming: renames, at: at))
        }

        public func state(
            _ statements: [(GitHub.Repository.Slug, Census.Repository.Statement)],
            placing placements: [Census.Placement] = [],
            renaming renames: [Census.Placement.Rename] = [],
            at: Time.Instant
        ) async throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try await Self.write(self, Census.Query.Stating(statements, placing: placements, renaming: renames, at: at))
        }

        public func placements(
            owner: GitHub.Owner.Login? = nil,
            repository: Census.Repository.ID? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Placement] {
            try await Self.placements(self, owner: owner, repository: repository)
        }

        public func placed() async throws(ISO.`9075`.Error) -> Int64? {
            try await Self.read(self, Census.Query.Placed())
        }

        public func allocations(repository: Census.Repository.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Allocations {
            try await Self.read(self, Census.Query.Allocations(repository: repository))
        }

        public func exceptions() async throws(ISO.`9075`.Error) -> [Census.Exception.Held] {
            try await Self.read(self, Census.Query.Exceptions())
        }

        public func issues(_ states: [(Census.Exception.Issue, GitHub.Issue.State)], at: Time.Instant) async throws(ISO.`9075`.Error) -> Swift.Int {
            try await Self.write(self, Census.Query.Issuing(states, at: at))
        }

        public func readiness(of repositories: [Census.Repository.ID]) async throws(ISO.`9075`.Error) -> [Census.Readiness] {
            try await Self.read(self, Census.Query.Readiness(of: repositories))
        }

        public func built(kind: Census.Check.Kind, limit: Cardinal = 60) async throws(ISO.`9075`.Error) -> [Census.Sweep.Built] {
            try await Self.read(self, Census.Query.Built(kind: kind, limit: limit))
        }

        public func candidacy(of repositories: [Census.Repository.ID]) async throws(ISO.`9075`.Error) -> [Census.Candidacy] {
            try await Self.read(self, Census.Query.Candidacy(of: repositories))
        }

        public func request(_ requests: [Census.Check.Request]) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.write(self, Census.Query.Requesting(requests.map(Census.Check.Request.Record.init)))
        }

        public func requests() async throws(ISO.`9075`.Error) -> [Census.Check.Request] {
            try await Self.read(self, Census.Query.Requests())
        }

        public func record(_ coverage: Census.Coverage) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.write(self, Census.Query.Covering(coverage))
        }

        public func coverage(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Coverage? {
            try await Self.read(self, Census.Query.Coverage(repository: repository))
        }

        public func record(_ conformances: Census.Conformances) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.write(self, Census.Query.Conforming(conformances))
        }

        public func conformances(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Conformances? {
            try await Self.read(self, Census.Query.Conformances(repository: repository))
        }

        public func record(_ unused: Census.Unused) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Self.write(self, Census.Query.Unusing(unused))
        }

        public func unused(repository: Census.Repository.ID) async throws(ISO.`9075`.Error) -> Census.Unused? {
            try await Self.read(self, Census.Query.Unused(repository: repository))
        }
    }

    extension Census.Store {
        static func placements(
            _ store: Self,
            owner: GitHub.Owner.Login?,
            repository: Census.Repository.ID?
        ) async throws(ISO.`9075`.Error) -> [Census.Placement] {
            try await store.database.read { connection throws(ISO.`9075`.Error) -> [Census.Placement] in
                try Census.Placement.Record.fetch.all(connection)
                    .compactMap(Census.Placement.init)
                    .filter { placement in
                        (owner.map { placement.repository.owner.underlying.lowercased() == $0.underlying.lowercased() } ?? true)
                            && (repository.map { placement.repository.description.lowercased() == $0.underlying.lowercased() } ?? true)
                    }
                    .sorted { first, second in
                        let (a, b) = (first.repository.owner.underlying.lowercased(), second.repository.owner.underlying.lowercased())
                        if a != b { return a.utf8.lexicographicallyPrecedes(b.utf8) }
                        return first.repository.name.underlying.lowercased().utf8.lexicographicallyPrecedes(second.repository.name.underlying.lowercased().utf8)
                    }
            }
        }
    }
#endif
