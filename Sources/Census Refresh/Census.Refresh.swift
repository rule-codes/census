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
    import Tagged
    public import Time

    extension Census {
        /// Keeps the census of one organization fresh without reading a repository itself: a reader on another machine
        /// reads what moved and sends it, and this stores each document as a run that carries every other repository over
        /// from the latest run. After a push, and on a timer, it only starts that reader, which compares the fleet's
        /// pushed heads with ``held()`` and reads what differs. So a missed push, a reader that failed and a census that
        /// holds nothing yet are all mended by the next start. Only repositories of the control organization are taken,
        /// and never one that `hidden` names. After each run it stores, it keeps the latest runs, at most `kept` of them
        /// and no more than together hold `revisions` revisions, and removes the rest with every revision no kept run
        /// holds (``Census/Store/prune(keeping:holding:)``). The documents of one reading are one run. One document is
        /// stored at a time, and a document not stored within `deadline` of its arrival is given up and rolled back,
        /// so that a reader that sends it again does not add to a store that is slow.
        public actor Refresh {
            let database: any ISO.`9075`.Database
            let source: Source
            let kept: Cardinal
            let revisions: Cardinal
            let deadline: Swift.Duration
            /// A deadline of `deadline` that starts when it is asked for, on the refresh's clock.
            let begin: @Sendable () -> Deadline
            let now: @Sendable () -> Time.Instant
            let say: @Sendable (Swift.String) -> Void
            /// The fleet as last listed; empty until the first listing.
            var fleet: Swift.Set<Census.Repository.ID> = []
            nonisolated let signals: AsyncStream<Void>
            let signal: AsyncStream<Void>.Continuation
            /// Whether a document is being stored, and the documents that wait for it, in the order they came.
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
        /// Notes that `repository` was pushed: the reader is started. A hidden repository, or one of another
        /// organization, is ignored.
        public func pushed(_ repository: GitHub.Repository.Slug) {
            guard repository.owner.underlying.lowercased() == source.control.underlying.lowercased(), !hides(repository.description) else { return }
            signal.yield()
        }

        /// Runs until cancelled: it starts the reader after each push, and every `interval` of `clock`, starting now,
        /// after it listed the fleet. Pushes that arrive while the reader is being started start it once more, together.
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

        /// What the census holds now, for its reader to compare the fleet with.
        public func held() async throws(Census.Refresh.Failure) -> Held {
            do throws(ISO.`9075`.Error) {
                return Held(reader: Census.Revision.Facts.version, heads: try await Self.heads(on: database))
            } catch {
                throw .database("\(error)")
            }
        }

        /// Stores the document in `bytes` as a run that carries every other repository of the latest run the fleet still
        /// holds. A document that names its reading joins the latest run when that run is of the same reading, so one
        /// reading is one run. A document of another reader's version, one that names a repository outside the control
        /// organization or a hidden one, and one read with uncommitted changes are refused whole, and nothing is stored.
        /// Documents are stored one at a time. When the document is not stored within the refresh's deadline, counted
        /// from now and the wait for an earlier document included, the store is given up after the statement that
        /// runs, nothing is stored, and the failure says so.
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

        /// Waits until no other document is being stored, then marks one as being stored.
        func enter() async {
            guard storing else {
                storing = true
                return
            }
            await withCheckedContinuation { waiting.append($0) }
        }

        /// Lets the next document that waits be stored.
        func leave() {
            if waiting.isEmpty {
                storing = false
            } else {
                waiting.removeFirst().resume()
            }
        }

        /// What `work` gives, or nil when it failed after `deadline` passed: at the deadline it is cancelled, and it ends
        /// after the statement that runs, rolled back. A store that commits at the deadline itself is answered as
        /// stored.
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
        /// Records the sweep whose record is `bytes`, naming the repositories of the control organization: each check
        /// and lint count is kept per repository, commit and kind or tool, and outlives the runs. A record that names a
        /// hidden repository is refused whole, and nothing is recorded.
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
        /// Records the harness run whose record is `bytes`, naming the repositories of the control organization, and
        /// answers how many results it wrote. A record that names a hidden repository is refused whole.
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
        /// Stores the listing whose document is `bytes`, of where every repository of the owners it names is held, in
        /// the place of what was held of those owners, and answers how many placements it wrote. A placement says
        /// nothing of a repository's code, so the listing may name private and hidden repositories: the pages show
        /// only what their answerer is told to. A document that is no listing is refused whole.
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

        /// Lists the fleet, so that a repository it no longer holds leaves the next run, and starts the reader.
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

        /// Starts the reader, and says so, or why it did not start.
        func start() async {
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

        /// Stores `reading` as ``received(_:)`` does, joining the latest run as `joining` says when it is of the same
        /// reading, and prunes. Both are one write: a store given up leaves the database as it was.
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

        /// The public repositories of the control organization that are neither archived nor disabled.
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

        /// Asks GitHub to run the source's workflow on the main branch of the control organization's `.github`
        /// repository. A stand-in until rule-codes/github#1 gives the client this request; it is deleted then.
        static func start(_ source: Source) async throws(Census.Refresh.Failure) {
            let address = "https://api.github.com/repos/\(source.control.underlying)/.github/actions/workflows/\(source.workflow)/dispatches"
            let message: IETF.RFC.`9110`.Message.Request<[Byte]>
            do {
                var headers = IETF.RFC.`9110`.Message.Headers()
                headers.append(try .init(name: "Accept", value: "application/vnd.github+json"))
                headers.append(try .init(name: "Authorization", value: "Bearer \(source.token)"))
                headers.append(try .init(name: "User-Agent", value: "census"))
                headers.append(try .init(name: "X-GitHub-Api-Version", value: "2022-11-28"))
                headers.append(try .init(name: "Content-Type", value: "application/json"))
                message = .init(method: .post, target: .resource(try IETF.RFC.`3986`.URI(address)), headers: headers, content: [Byte](utf8: #"{"ref":"main"}"#))
            } catch {
                throw .start("the request could not be written")
            }
            let response: IETF.RFC.`9110`.Message.Response<[Byte]>
            do throws(HTTP.Client.Error) {
                response = try await source.http.send(message)
            } catch {
                throw .start("\(error)")
            }
            guard response.status.code == 204 else { throw .start("GitHub answered \(response.status.code)") }
        }
    }
#endif
