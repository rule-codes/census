#if Refresh
    import Byte
    public import Cardinal
    public import Census
    import Census_Inventory
    import Census_Store
    public import GitHub
    import GitHub_HTTP_Client
    import HTTP
    import HTTP_Client
    public import ISO_9075_Call_Level_Interface
    import IETF_RFC_3986
    import IETF_RFC_9110
    import JSON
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
            let now: @Sendable () -> Time.Instant
            let say: @Sendable (Swift.String) -> Void
            var fleet: Swift.Set<Census.Repository.ID> = []
            nonisolated let signals: AsyncStream<Void>
            let signal: AsyncStream<Void>.Continuation
            var storing = false
            var waiting: [CheckedContinuation<Void, Never>] = []

            public init<Database: ISO.`9075`.Database>(
                database: Database,
                source: Source,
                keeping kept: Cardinal = 100,
                holding revisions: Cardinal = 2_000,
                deadline: Swift.Duration = .seconds(25),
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
                self.now = now
                self.say = say
                (signals, signal) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
            }
        }
    }

    extension Census.Refresh {
        public func pushed(_ repository: GitHub.Repository.Slug) {
            guard repository.owner.underlying.lowercased() == source.control.underlying.lowercased(), !hides(repository.description) else { return }
            signal.yield()
        }

        public func run(every interval: Swift.Duration, clock: some Clock<Swift.Duration>) async {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { [signals] in
                    for await _ in signals { await self.start() }
                }
                group.addTask {
                    while !Task.isCancelled {
                        await self.list()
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
                guard repository.lowercased().hasPrefix(source.control.underlying.lowercased() + "/"), !hides(repository) else {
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
            return ingestion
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
        public func swept(_ bytes: [Swift.UInt8]) async throws(Census.Refresh.Failure) -> Census.Sweep.Recorded {
            let sweep: Census.Sweep
            do throws(Census.Inventory.Error) {
                sweep = try Census.Sweep(parsing: bytes, organization: source.control)
            } catch {
                throw .document("\(error)")
            }
            let named = sweep.checks.map(\.repository) + sweep.lint.map(\.repository)
            if let hidden = named.first(where: { hides($0.underlying) }) {
                throw .refused("\(hidden.underlying) is no repository of this census")
            }
            let recorded: Census.Sweep.Recorded
            do throws(ISO.`9075`.Error) {
                recorded = try await Self.record(sweep, on: database)
            } catch {
                throw .database("\(error)")
            }
            say("census: the \(sweep.kind.rawValue) sweep \(sweep.run) wrote \(recorded.checks) checks, \(recorded.lint) lint counts and \(recorded.results) results")
            return recorded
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
            if hides(interface.repository.underlying) {
                throw .refused("\(interface.repository.underlying) is no repository of this census")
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
            if hides(coverage.repository.underlying) {
                throw .refused("\(coverage.repository.underlying) is no repository of this census")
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
            if hides(conformances.repository.underlying) {
                throw .refused("\(conformances.repository.underlying) is no repository of this census")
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
            if hides(unused.repository.underlying) {
                throw .refused("\(unused.repository.underlying) is no repository of this census")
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
            if let hidden = harness.results.first(where: { hides($0.repository.underlying) }) {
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
            return written
        }
    }

    extension Census.Refresh {
        func hides(_ repository: Swift.String) -> Swift.Bool {
            source.hidden.contains { $0.underlying.lowercased() == repository.lowercased() }
        }

        func list() async {
            do throws(Census.Refresh.Failure) {
                let listed = try await Self.listing(source)
                fleet = Swift.Set(listed.map(\.description).filter { !hides($0) }.map { Census.Repository.ID($0) })
                say("census: \(fleet.count) public repositories")
            } catch {
                say("census: the fleet could not be listed: \(error)")
            }
            signal.yield()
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

        static func heads<Database: ISO.`9075`.Database>(on database: Database) async throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
            try await Census.Store(database).heads()
        }

        static func record<Database: ISO.`9075`.Database>(
            _ sweep: Census.Sweep,
            on database: Database
        ) async throws(ISO.`9075`.Error) -> Census.Sweep.Recorded {
            try await Census.Store(database).record(sweep)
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
            try await database.write { connection throws(ISO.`9075`.Error) in
                let ingestion = try Census.Store<Database>.ingest(reading, joining: joining, within: fleet, on: connection)
                try Census.Store<Database>.prune(keeping: kept, holding: revisions, on: connection)
                return ingestion
            }
        }

        static func listing(_ source: Source) async throws(Census.Refresh.Failure) -> [GitHub.Repository.Slug] {
            let client = GitHub.Organization.Repositories.Client(http: source.http, token: source.token)
            guard let first = GitHub.Page.Number(rawValue: 1), let size = GitHub.Page.Size(rawValue: 100),
                let limit = GitHub.Traversal.Limit(pages: 100, items: 10_000)
            else { throw .listing("the listing's limits are out of range") }
            let request = GitHub.Organization.Repositories(organization: .init(source.control.underlying), type: .all, page: first, size: size)
            do {
                let summaries = try await client.all(request, limit: limit, duplicate: .first, order: .server)
                return
                    summaries
                    .filter { !$0.archived && !$0.disabled && $0.visibility == .public }
                    .map { GitHub.Repository.Slug(owner: source.control, name: $0.name) }
            } catch {
                throw .listing("cannot list the repositories of \(source.control): \(error)")
            }
        }

        static let waiting: Swift.Set<Swift.String> = ["requested", "queued", "pending", "waiting"]

        static func waits(_ source: Source) async throws(Census.Refresh.Failure) -> Swift.Bool {
            let response = try await send(source, .get, "runs?per_page=20", content: [])
            guard response.status.code == 200 else { throw .start("GitHub answered \(response.status.code) to the list of runs") }
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(Swift.String(decoding: response.content ?? [], as: Swift.UTF8.self))
            } catch {
                throw .start("the list of runs is no JSON: \(error)")
            }
            guard let runs = document["workflow_runs"].array else { throw .start("the list of runs holds no workflow_runs") }
            return runs.contains { Swift.String($0["status"]).map(waiting.contains) ?? false }
        }

        static func start(_ source: Source) async throws(Census.Refresh.Failure) {
            let response = try await send(source, .post, "dispatches", content: [Byte](utf8: #"{"ref":"main"}"#))
            guard response.status.code == 204 else { throw .start("GitHub answered \(response.status.code)") }
        }

        static func send(
            _ source: Source,
            _ method: IETF.RFC.`9110`.Method,
            _ path: Swift.String,
            content: [Byte]
        ) async throws(Census.Refresh.Failure) -> IETF.RFC.`9110`.Message.Response<[Byte]> {
            let address = "https://api.github.com/repos/\(source.control.underlying)/.github/actions/workflows/\(source.workflow)/\(path)"
            let message: IETF.RFC.`9110`.Message.Request<[Byte]>
            do {
                var headers = IETF.RFC.`9110`.Message.Headers()
                headers.append(try .init(name: "Accept", value: "application/vnd.github+json"))
                headers.append(try .init(name: "Authorization", value: "Bearer \(source.token)"))
                headers.append(try .init(name: "User-Agent", value: "census"))
                headers.append(try .init(name: "X-GitHub-Api-Version", value: "2022-11-28"))
                if !content.isEmpty { headers.append(try .init(name: "Content-Type", value: "application/json")) }
                message = .init(method: method, target: .resource(try IETF.RFC.`3986`.URI(address)), headers: headers, content: content)
            } catch {
                throw .start("the request could not be written")
            }
            do throws(HTTP.Client.Error) {
                return try await source.http.send(message)
            } catch {
                throw .start("\(error)")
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
            if let hidden = plan.parts.flatMap(\.repositories).first(where: { hides($0.underlying) }) {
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
#endif
