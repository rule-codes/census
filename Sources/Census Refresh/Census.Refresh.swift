#if Refresh
    public import Byte
    public import Cardinal
    public import Census
    import Census_Inventory
    import Census_Rules
    import Census_Store
    public import GitHub
    import GitHub_HTTP_Client
    import HTTP
    import HTTP_Client
    import IETF_RFC_3986
    public import IETF_RFC_9110
    public import ISO_9075_Call_Level_Interface
    import JSON
    import Operation
    import Operation_Walk
    import Tagged
    public import Time

    extension Census {
        public actor Refresh {
            let database: any ISO.`9075`.Database
            let source: Source
            let kept: Cardinal
            let revisions: Cardinal
            let deadline: Swift.Duration
            let begin: @Sendable () -> Deadline
            let settling: Swift.Duration
            let pause: @Sendable (Swift.Duration) async -> Swift.Bool
            let now: @Sendable () -> Time.Instant
            let say: @Sendable (Swift.String) -> Void
            var fleet: Swift.Set<Census.Repository.ID> = []
            nonisolated let signals: AsyncStream<Void>
            let signal: AsyncStream<Void>.Continuation
            var storing = false
            var waiting: [CheckedContinuation<Void, Never>] = []
            var stores = 0
            var deriving: Task<Void, Never>?

            public init<Database: ISO.`9075`.Database>(
                database: Database,
                source: Source,
                keeping kept: Cardinal = 100,
                holding revisions: Cardinal = 2_000,
                deadline: Swift.Duration = .seconds(25),
                settling: Swift.Duration = .seconds(30),
                clock: some Clock<Swift.Duration>,
                now: @escaping @Sendable () -> Time.Instant,
                say: @escaping @Sendable (Swift.String) -> Void
            ) {
                self.database = database
                self.source = source
                self.kept = kept
                self.revisions = revisions
                self.deadline = deadline
                self.begin = { Deadline(deadline, on: clock) }
                self.settling = settling
                self.pause = { span in
                    do {
                        try await clock.sleep(for: span)
                        return true
                    } catch {
                        return false
                    }
                }
                self.now = now
                self.say = say
                (signals, signal) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
            }

            deinit {
                deriving?.cancel()
            }
        }
    }

    extension Census.Refresh {
        public func pushed(_ repository: GitHub.Repository.Slug) {
            guard holds(repository.description) else { return }
            signal.yield()
        }

        public func run(every interval: Swift.Duration, clock: some Clock<Swift.Duration>) async {
            derive()
            await withTaskGroup(of: Void.self) { group in
                group.addTask { [signals] in
                    for await _ in signals { await self.start() }
                }
                group.addTask {
                    while !Task.isCancelled {
                        await self.list()
                        await self.issues()
                        await self.derive()
                        do { try await clock.sleep(for: interval) } catch { return }
                    }
                }
                await group.waitForAll()
            }
        }

        public func held() async throws(Census.Refresh.Failure) -> Held {
            do throws(ISO.`9075`.Error) {
                return Held(reader: Census.Revision.Facts.version, heads: try await Self.heads(on: database))
            } catch {
                throw .database("\(error)")
            }
        }

        public func received(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Census.Run.Ingestion {
            let limit = begin()
            let at = now()
            let document: Census.Inventory.Document
            do throws(Census.Inventory.Error) {
                document = try Census.Inventory.Document(parsing: bytes)
            } catch {
                throw .document("\(error)")
            }
            guard document.reader == Census.Revision.Facts.version else {
                throw .refused("the document's reader is version \(document.reader.underlying); this census stores version \(Census.Revision.Facts.version.underlying)")
            }
            let reading: Census.Run.Reading
            do throws(Census.Inventory.Error) {
                reading = try Census.Run.Reading(document.tables, name: document.reading ?? "\(at.seconds)", at: at)
            } catch {
                throw .document("\(error)")
            }
            guard !reading.revisions.isEmpty else { throw .refused("the document holds no repository") }
            for facts in reading.revisions {
                let repository = facts.revision.repository.id.underlying
                guard holds(repository) else {
                    throw .refused("\(repository) is no repository of this census")
                }
                guard !facts.revision.dirty else { throw .refused("\(repository) was read with uncommitted changes") }
            }
            let joining: Census.Run.Joining = document.reading == nil ? .never : .latest
            let (fleet, kept, revisions, database) = (fleet.isEmpty ? nil : fleet, kept, revisions, database)
            guard !limit.passed() else {
                throw .database("the document was not stored within \(deadline): its store was cancelled and is rolled back")
            }
            let work = Task { @concurrent () async -> Swift.Result<Census.Run.Ingestion, ISO.`9075`.Error> in
                await self.enter()
                let result: Swift.Result<Census.Run.Ingestion, ISO.`9075`.Error>
                do throws(ISO.`9075`.Error) {
                    if Task.isCancelled { throw .transaction("cancelled before it began") }
                    result = .success(try await Self.store(reading, joining: joining, within: fleet, keeping: kept, holding: revisions, on: database))
                } catch {
                    result = .failure(error)
                }
                await self.leave()
                return result
            }
            let ingestion: Census.Run.Ingestion
            switch await Self.within(limit, work) {
            case .none:
                say("census: a document of \(reading.revisions.count) repositories was given up after \(deadline)")
                throw .database("the document was not stored within \(deadline): its store was cancelled and is rolled back")

            case .some(.failure(let error)):
                throw .database("\(error)")

            case .some(.success(let stored)):
                ingestion = stored
            }
            let took = limit.elapsed()
            say("census: run \(ingestion.run.underlying) holds \(reading.revisions.map(\.revision.repository.id.underlying).joined(separator: ", ")) in \(took)")
            stores += 1
            derive()
            return ingestion
        }

        func derive() {
            guard deriving == nil else { return }
            deriving = Task { await self.settle() }
        }

        func settle() async {
            defer { deriving = nil }
            var seen = -1
            while seen != stores {
                seen = stores
                guard await pause(settling) else { return }
                guard seen == stores else { continue }
                let started = begin()
                do throws(ISO.`9075`.Error) {
                    if let run = try await Self.derive(on: database) {
                        say("census: run \(run.underlying) was derived in \(started.elapsed())")
                    }
                } catch {
                    say("census: the latest run was not derived: \(error)")
                    return
                }
            }
        }

        static func derive<Database: ISO.`9075`.Database>(on database: Database) async throws(ISO.`9075`.Error) -> Census.Run.ID? {
            try await Census.Store(database).derive()
        }

        func enter() async {
            guard storing else {
                storing = true
                return
            }
            await withCheckedContinuation { waiting.append($0) }
        }

        func leave() {
            if waiting.isEmpty {
                storing = false
            } else {
                waiting.removeFirst().resume()
            }
        }

        static func within<Value: Swift.Sendable>(
            _ deadline: Deadline,
            _ work: Task<Swift.Result<Value, ISO.`9075`.Error>, Never>
        ) async -> Swift.Result<Value, ISO.`9075`.Error>? {
            let timer = Task {
                guard await deadline.reached() else { return false }
                work.cancel()
                return true
            }
            let result = await work.value
            timer.cancel()
            let passed = await timer.value
            return if passed, case .failure = result { nil } else { result }
        }
    }

    extension Census.Refresh {
        func renames() async throws(Census.Refresh.Failure) -> [Swift.String: Census.Repository.ID] {
            let placements: [Census.Placement]
            do throws(ISO.`9075`.Error) {
                placements = try await Self.placements(on: database)
            } catch {
                throw .database("\(error)")
            }
            return Census.Placement.renames(of: placements)
        }

        public func swept(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Census.Sweep.Recorded {
            let organization = source.control
            let renamed = try await self.renames()
            let header = try bytes.span.bytes { (span: borrowing Swift.Span<Byte>) throws(Census.Refresh.Failure) -> Census.Sweep.Header in
                try self.checked(span, organization: organization, renamed: renamed)
            }
            let recorded: Census.Sweep.Recorded
            do throws(ISO.`9075`.Error) {
                recorded = try await Self.record(header, on: database) { each throws(ISO.`9075`.Error) in
                    try bytes.span.bytes { (span: borrowing Swift.Span<Byte>) throws(ISO.`9075`.Error) in
                        do throws(Census.Sweep.Failure<ISO.`9075`.Error>) {
                            try Census.Sweep.parts(reading: span, header: header, organization: organization, renamed: renamed, each)
                        } catch {
                            switch error {
                            case .part(let failure): throw failure
                            case .document(let failure): throw .execution("the sweep read once could not be read again: \(failure)")
                            }
                        }
                    }
                }
            } catch {
                throw .database("\(error)")
            }
            say("census: the \(header.kind.rawValue) sweep \(header.run) wrote \(recorded.checks) checks, \(recorded.lint) lint counts and \(recorded.results) results")
            return recorded
        }

        func checked(_ span: borrowing Swift.Span<Byte>, organization: GitHub.Owner.Login, renamed: [Swift.String: Census.Repository.ID] = [:]) throws(Census.Refresh.Failure) -> Census.Sweep.Header {
            let header: Census.Sweep.Header
            do throws(Census.Inventory.Error) {
                header = try Census.Sweep.header(reading: span)
            } catch {
                throw .document("\(error)")
            }
            do throws(Census.Sweep.Failure<Census.Refresh.Failure>) {
                try Census.Sweep.parts(reading: span, header: header, organization: organization, renamed: renamed) { part throws(Census.Refresh.Failure) in
                    guard holds(part.repository.underlying) else { throw .refused("\(part.repository.underlying) is no repository of this census") }
                }
            } catch {
                switch error {
                case .document(let failure): throw .document("\(failure)")
                case .part(let failure): throw failure
                }
            }
            return header
        }
    }

    extension Census.Refresh {
        public func interfaced(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Cardinal {
            let interface: Census.Interface
            do throws(Census.Inventory.Error) {
                interface = try Census.Interface(parsing: bytes)
            } catch {
                throw .document("\(error)")
            }
            let written: Cardinal
            do throws(ISO.`9075`.Error) {
                written = try await Self.record(interface, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the interface of \(interface.repository.underlying) at \(interface.head) wrote \(written) symbols")
            return written
        }
    }

    extension Census.Refresh {
        public func covered(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Cardinal {
            let coverage: Census.Coverage
            do throws(Census.Inventory.Error) {
                coverage = try Census.Coverage(parsing: bytes)
            } catch {
                throw .document("\(error)")
            }
            let written: Cardinal
            do throws(ISO.`9075`.Error) {
                written = try await Self.record(coverage, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the coverage of \(coverage.repository.underlying) at \(coverage.head) wrote \(written) functions")
            return written
        }
    }

    extension Census.Refresh {
        public func conformed(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Cardinal {
            let conformances: Census.Conformances
            do throws(Census.Inventory.Error) {
                conformances = try Census.Conformances(parsing: bytes)
            } catch {
                throw .document("\(error)")
            }
            let written: Cardinal
            do throws(ISO.`9075`.Error) {
                written = try await Self.record(conformances, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the conformances of \(conformances.repository.underlying) at \(conformances.head) wrote \(written) answers")
            return written
        }
    }

    extension Census.Refresh {
        public func unused(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Cardinal {
            let unused: Census.Unused
            do throws(Census.Inventory.Error) {
                unused = try Census.Unused(parsing: bytes)
            } catch {
                throw .document("\(error)")
            }
            let written: Cardinal
            do throws(ISO.`9075`.Error) {
                written = try await Self.record(unused, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the unused of \(unused.repository.underlying) at \(unused.head) wrote \(written) symbols")
            return written
        }
    }

    extension Census.Refresh {
        public func harnessed(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Cardinal {
            let harness: Census.Harness
            do throws(Census.Inventory.Error) {
                harness = try Census.Harness(parsing: bytes, organization: source.control)
            } catch {
                throw .document("\(error)")
            }
            if let hidden = harness.results.first(where: { !holds($0.repository.underlying) }) {
                throw .refused("\(hidden.repository.underlying) is no repository of this census")
            }
            let written: Cardinal
            do throws(ISO.`9075`.Error) {
                written = try await Self.record(harness, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the harness (\(harness.tool)) \(harness.run) wrote \(written) results")
            return written
        }
    }

    extension Census.Refresh {
        public func placed(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Cardinal {
            let listing: Census.Placement.Listing
            do throws(Census.Inventory.Error) {
                listing = try Census.Placement.Listing(parsing: bytes)
            } catch {
                throw .document("\(error)")
            }
            let written: Cardinal
            do throws(ISO.`9075`.Error) {
                written = try await Self.place(listing, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: a listing of \(listing.owners.count) owners placed \(written) repositories")
            stores += 1
            derive()
            return written
        }

        public func state(
            _ changes: [(GitHub.Repository.Slug, Census.Repository.Statement.Change)],
            placing placements: [Census.Placement] = [],
            renaming renames: [Census.Placement.Rename] = [],
            at: Time.Instant
        ) async throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            let stated = try await Self.state(changes, placing: placements, renaming: renames, at: at, on: database)
            stores += 1
            derive()
            return stated
        }
    }

    extension Census.Refresh {
        func holds(_ repository: Swift.String) -> Swift.Bool {
            guard let slash = repository.firstIndex(of: "/") else { return false }
            let owner = repository[..<slash].lowercased()
            return source.owners.contains { $0.underlying.lowercased() == owner }
        }

        func list() async {
            do throws(Census.Refresh.Failure) {
                let listed = try await Self.listing(source)
                fleet = Swift.Set(listed.map { Census.Repository.ID($0.description) })
                say("census: \(fleet.count) repositories")
            } catch {
                say("census: the fleet could not be listed: \(error)")
            }
            signal.yield()
        }

        func issues() async {
            let held: [Census.Exception.Held]
            do throws(ISO.`9075`.Error) {
                held = try await Self.exceptions(on: database)
            } catch {
                say("census: the exceptions could not be read: \(error)")
                return
            }
            var asked: [Census.Exception.Issue] = []
            for issue in held.map(\.exception.issue) where !asked.contains(issue) { asked.append(issue) }
            guard !asked.isEmpty else { return }
            let read = await Self.issues(asked, of: source, say: say)
            do throws(ISO.`9075`.Error) {
                _ = try await Self.issues(read, at: now(), on: database)
            } catch {
                say("census: the states of \(read.count) issues could not be kept: \(error)")
            }
        }

        static func issues(
            _ issues: [Census.Exception.Issue],
            of source: Source,
            say: @Sendable (Swift.String) -> Void
        ) async -> [(Census.Exception.Issue, GitHub.Issue.State)] {
            let github: GitHub.API
            do throws(Census.Refresh.Failure) {
                github = try source.api { reason in .issues(reason) }
            } catch {
                say("census: the issues of exceptions could not be read: \(error)")
                return []
            }
            var read: [(Census.Exception.Issue, GitHub.Issue.State)] = []
            for issue in issues {
                do throws(GitHub.Failure) {
                    read.append((issue, try await github.issues.read(issue.repository, number: issue.number.underlying).state))
                } catch {
                    say("census: issue \(issue) could not be read: \(Self.text(error, reading: "issue \(issue)"))")
                }
            }
            return read
        }

        static func exceptions<Database: ISO.`9075`.Database>(on database: Database) async throws(ISO.`9075`.Error) -> [Census.Exception.Held] {
            try await Census.Store(database).exceptions()
        }

        static func issues<Database: ISO.`9075`.Database>(
            _ states: [(Census.Exception.Issue, GitHub.Issue.State)],
            at: Time.Instant,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Swift.Int {
            try await Census.Store(database).issues(states, at: at)
        }

        func start() async {
            do throws(Census.Refresh.Failure) {
                if try await Self.waits(source) {
                    say("census: a run of the reader waits already and reads this push")
                    return
                }
            } catch {
                say("census: whether a run of the reader waits is not known (\(error)); it is started")
            }
            do throws(Census.Refresh.Failure) {
                try await Self.start(source)
                say("census: the reader was started")
            } catch {
                say("census: the reader was not started: \(error)")
            }
        }

        static func placements<Database: ISO.`9075`.Database>(on database: Database) async throws(ISO.`9075`.Error) -> [Census.Placement] {
            try await Census.Store(database).placements()
        }

        static func heads<Database: ISO.`9075`.Database>(on database: Database) async throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
            try await Census.Store(database).heads()
        }

        static func record<Database: ISO.`9075`.Database>(
            _ header: Census.Sweep.Header,
            on database: Database,
            parts: @escaping @Sendable (_ each: (Census.Sweep.Part) throws(ISO.`9075`.Error) -> Void) throws(ISO.`9075`.Error) -> Void
        ) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await Census.Store(database).record(header, parts: parts)
        }

        static func record<Database: ISO.`9075`.Database>(
            _ sweep: Census.Sweep,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await Census.Store(database).record(sweep)
        }

        static func state<Database: ISO.`9075`.Database>(
            _ changes: [(GitHub.Repository.Slug, Census.Repository.Statement.Change)],
            placing placements: [Census.Placement],
            renaming renames: [Census.Placement.Rename],
            at: Time.Instant,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Swift.Result<Cardinal, Census.Repository.Statement.Refusal> {
            try await Census.Store(database).state(changes, placing: placements, renaming: renames, at: at)
        }

        static func place<Database: ISO.`9075`.Database>(
            _ listing: Census.Placement.Listing,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Census.Store(database).place(listing)
        }

        static func record<Database: ISO.`9075`.Database>(
            _ report: Census.Coverage,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Census.Store(database).record(report)
        }

        static func record<Database: ISO.`9075`.Database>(
            _ report: Census.Conformances,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Census.Store(database).record(report)
        }

        static func record<Database: ISO.`9075`.Database>(
            _ report: Census.Unused,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Census.Store(database).record(report)
        }

        static func record<Database: ISO.`9075`.Database>(
            _ interface: Census.Interface,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Census.Store(database).record(interface)
        }

        static func record<Database: ISO.`9075`.Database>(
            _ harness: Census.Harness,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Cardinal {
            try await Census.Store(database).record(harness)
        }

        static func store<Database: ISO.`9075`.Database>(
            _ reading: Census.Run.Reading,
            carrying: Swift.Bool,
            within fleet: Swift.Set<Census.Repository.ID>?,
            keeping kept: Cardinal,
            holding revisions: Cardinal,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            let store = Census.Store(database)
            let ingestion =
                carrying ? try await store.ingest(reading, carrying: nil, within: fleet) : try await store.ingest(reading)
            try await store.prune(keeping: kept, holding: revisions)
            return ingestion
        }

        static func store<Database: ISO.`9075`.Database>(
            _ reading: Census.Run.Reading,
            joining: Census.Run.Joining,
            within fleet: Swift.Set<Census.Repository.ID>?,
            keeping kept: Cardinal,
            holding revisions: Cardinal,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
            try await database.write { connection throws(ISO.`9075`.Error) -> Census.Run.Ingestion in
                let ingestion = try Census.Query.Joining(reading, joining: joining, within: fleet).run(connection)
                try Census.Query.Trimming(keeping: kept, holding: revisions).run(connection)
                return ingestion
            }
        }

        static func listing(_ source: Source) async throws(Census.Refresh.Failure) -> [GitHub.Repository.Slug] {
            var repositories: [GitHub.Repository.Slug] = []
            for owner in source.owners { repositories += try await listing(owner, of: source) }
            return repositories
        }

        static func listing(_ owner: GitHub.Owner.Login, of source: Source) async throws(Census.Refresh.Failure) -> [GitHub.Repository.Slug] {
            guard let size = GitHub.Page.Size(rawValue: 100), let limit = Operation.Walk.Limit(pages: 100, items: 10_000)
            else { throw .listing("the listing's limits are out of range") }
            let github = try source.api { reason in .listing(reason) }
            let request = GitHub.Organization.Repositories(organization: .init(owner.underlying), type: .all, page: .first, size: size)
            do {
                let summaries = try await GitHub.Traversal.walk(
                    github.organizations,
                    GitHub.Organizations.Repositories.self,
                    from: request,
                    limit: limit,
                    duplicate: .first,
                    order: .server
                )
                return
                    summaries
                    .filter { !$0.archived && !$0.disabled }
                    .map { GitHub.Repository.Slug(owner: owner, name: $0.name) }
            } catch {
                throw .listing("cannot list the repositories of \(owner): \(error)")
            }
        }

        static let waiting: Swift.Set<GitHub.Workflow.Run.Status> = [.requested, .queued, .pending, .waiting]

        static func waits(_ source: Source) async throws(Census.Refresh.Failure) -> Swift.Bool {
            guard let size = GitHub.Page.Size(rawValue: 20) else { throw .start("the page size is out of range") }
            let github = try source.api { reason in .start(reason) }
            do throws(GitHub.Failure) {
                let runs = try await github.workflows.runs(.init(repository: source.workflows, workflow: .file(source.workflow), size: size))
                return runs.items.contains { $0.status.map(waiting.contains) ?? false }
            } catch {
                throw .start(Self.text(error, reading: "the list of runs"))
            }
        }

        static func start(_ source: Source) async throws(Census.Refresh.Failure) {
            let github = try source.api { reason in .start(reason) }
            do throws(GitHub.Failure) {
                try await github.workflows.dispatch(source.workflows, workflow: .file(source.workflow), .init(ref: "main"))
            } catch {
                throw .start(Self.text(error, reading: "the dispatch"))
            }
        }

        static func text(_ failure: GitHub.Failure, reading what: Swift.String) -> Swift.String {
            switch failure {
            case .refused(_, let status): "GitHub answered \(status.code)"
            case .unreadable: "GitHub's answer to \(what) could not be read"
            case .unprintable: "the request could not be written"
            case .unreachable: "GitHub could not be reached"
            default: "\(failure)"
            }
        }
    }

    extension Census.Refresh {
        public func planned(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Census.Sweep.Plan {
            let plan: Census.Sweep.Plan
            do throws(Census.Inventory.Error) {
                plan = try Census.Sweep.Plan(parsing: bytes, organization: source.control)
            } catch {
                throw .document("\(error)")
            }
            if let hidden = plan.parts.flatMap(\.repositories).first(where: { !holds($0.underlying) }) {
                throw .refused("\(hidden.underlying) is no repository of this census")
            }
            do throws(ISO.`9075`.Error) {
                try await Census.Sweep.Plan.record(plan, in: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the \(plan.kind) sweep \(plan.run) plans \(plan.parts.count) parts of \(plan.parts.flatMap(\.repositories).count) repositories")
            return plan
        }
    }

    extension Census.Refresh {
        public typealias Request = IETF.RFC.`9110`.Message.Request<[Byte]>
        public typealias Answer = IETF.RFC.`9110`.Message.Response<[Byte]>

        public func answer(
            _ request: Request,
            readers secret: Swift.String?,
            onIngested: (@Sendable () -> Void)? = nil
        ) async -> Answer? {
            guard let route = Hook.Route(request) else { return nil }
            do throws(Failure) {
                if route == .readings, request.method == .get {
                    return Self.json(.ok, JSON(try await self.held()))
                }
                guard let secret else { return Answer(status: .notFound, headers: [], content: []) }
                guard request.method == .post else { return Answer(status: .methodNotAllowed, headers: [], content: []) }
                let body = (request.content ?? []).map(\.bitPattern)
                let signature = request.headers[IETF.RFC.`9110`.Field.Name(unchecked: Hook.signature)].first?.text ?? ""
                guard Hook.verifies(signature, body: body, secret: secret) else {
                    return Answer(status: .unauthorized, headers: [], content: [])
                }
                switch route {
                case .readings:
                    let ingestion = try await self.received(body)
                    onIngested?()
                    return Self.json(.created, JSON(ingestion))

                case .sweeps:
                    let recorded = try await self.swept(body)
                    return Self.json(
                        .created,
                        .object([
                            ("checks", .number(Swift.Int(clamping: recorded.checks))),
                            ("lint", .number(Swift.Int(clamping: recorded.lint))),
                        ])
                    )

                case .plans:
                    let plan = try await self.planned(body)
                    onIngested?()
                    return Self.json(
                        .created,
                        .object([
                            ("parts", .number(plan.parts.count)),
                            ("repositories", .number(plan.parts.flatMap(\.repositories).count)),
                        ])
                    )

                case .harnesses:
                    let written = try await self.harnessed(body)
                    return Self.json(.created, .object([("results", .number(Swift.Int(clamping: written)))]))

                case .interfaces:
                    let written = try await self.interfaced(body)
                    return Self.json(.created, .object([("symbols", .number(Swift.Int(clamping: written)))]))

                case .coverages:
                    let written = try await self.covered(body)
                    return Self.json(.created, .object([("functions", .number(Swift.Int(clamping: written)))]))

                case .conformances:
                    let written = try await self.conformed(body)
                    return Self.json(.created, .object([("answers", .number(Swift.Int(clamping: written)))]))

                case .unused:
                    let written = try await self.unused(body)
                    return Self.json(.created, .object([("symbols", .number(Swift.Int(clamping: written)))]))

                case .placements:
                    let written = try await self.placed(body)
                    return Self.json(.created, .object([("placed", .number(Swift.Int(clamping: written)))]))
                }
            } catch {
                switch error {
                case .document(let reason):
                    return Self.json(.badRequest, .object([("error", .string(reason))]))

                case .refused(let reason):
                    return Self.json(.init(422), .object([("error", .string(reason))]))

                case .listing, .start, .database, .issues:
                    return Self.json(.serviceUnavailable, .object([("error", .string("the census could not be written just now"))]))
                }
            }
        }

        static func json(_ status: IETF.RFC.`9110`.Status, _ json: JSON) -> Answer {
            Answer(
                status: status,
                headers: [IETF.RFC.`9110`.Field(name: .contentType, value: IETF.RFC.`9110`.Field.Value(unchecked: "application/json"))],
                content: [Byte](utf8: json.serialize())
            )
        }
    }
#endif
