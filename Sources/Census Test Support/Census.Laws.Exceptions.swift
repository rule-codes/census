#if Store && Rules
    public import Census
    import Census_Rules
    import Census_Store
    import Git
    import GitHub
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Migrations
    import Tagged
    import Time

    extension Census.Laws {
        public static func exceptions<Database: ISO.`9075`.Database>(
            on database: Database
        ) async throws(ISO.`9075`.Error) -> [Violation] {
            var violations: [Violation] = []
            func expect<Value: Equatable>(_ law: Swift.String, _ actual: Value, _ expected: Value) {
                if actual != expected { violations.append(.init(law: law, expected: "\(expected)", actual: "\(actual)")) }
            }
            func at(_ seconds: Swift.Int64) -> Time.Instant { .init(secondsSinceUnixEpoch: seconds) }
            let store = Census.Store(database)
            do throws(SQL.Migrator<Database>.Error) {
                try await store.install()
            } catch {
                return [.init(law: "the schema installs", expected: "no error", actual: "\(error)")]
            }
            _ = try await store.ingest(Census.Run.Reading.sound)
            guard
                let (repository, read) = try await store.heads().min(by: { $0.key.underlying < $1.key.underlying }),
                let head = Git.Object.ID(rawValue: read),
                let slug = GitHub.Repository.Slug(repository.underlying)
            else {
                return [.init(law: "a sound reading holds a head", expected: "a head", actual: "none")]
            }
            for (index, kind) in Census.Check.Kind.allCases.filter(\.isGate).enumerated() {
                let state: Census.Check.State =
                    switch kind {
                    case .windows: .excepted
                    case .embedded: .offplatform
                    case .allocations: .empty
                    default: .green
                    }
                _ = try await store.record(
                    .invented(kind, at: 100 + Swift.Int64(index), checks: [(repository, head, state)], lint: Census.Lint.Tool.allCases.map { (repository, head, $0, 0) })
                )
            }
            func ready() async throws(ISO.`9075`.Error) -> [Swift.String] {
                try await store.readiness(of: [repository]).first?.missing ?? ["no answer"]
            }
            expect("an excepted check without an exception does not pass", try await ready(), ["windows: exception without an open issue"])
            _ = try await store.place(
                .init(owners: [slug.owner], placements: [.init(repository: slug, visibility: .public, archived: false, statement: .init(class: .atom))], at: at(1))
            )
            guard let issue = Census.Exception.Issue("stack/alpha#7") else { return violations }
            let stated = Census.Repository.Statement(exceptions: [.init(kind: .windows, issue: issue, who: "law")])
            expect("an exception is stated", try await store.state([(slug, .init(stated, naming: [.exceptions]))], at: at(10)), .success(1))
            let unread = Census.Exception.Held(repository: repository, exception: .init(kind: .windows, issue: issue, who: "law", at: at(10)), state: nil)
            expect("a stated exception takes the time of its statement, and its issue is not read", try await store.exceptions(), [unread])
            expect("an exception whose issue is not read does not pass", try await ready(), ["windows: exception without an open issue"])
            expect("a stated exception leaves the rest of the row", try await store.placements().first?.statement.class, .atom)
            expect("an issue's state is kept", try await store.issues([(issue, .open)], at: at(20)), 1)
            expect("an exception whose issue is open passes", try await ready(), [])
            expect(
                "readiness lists the exception with its issue",
                try await store.readiness(of: [repository]).first?.exceptions,
                [.init(repository: repository, exception: unread.exception, state: .open)]
            )
            _ = try await store.issues([(issue, .closed)], at: at(30))
            expect("an exception whose issue is closed does not pass", try await ready(), ["windows: exception without an open issue"])
            _ = try await store.issues([(issue, .open)], at: at(25))
            expect("an earlier read of an issue keeps a later one", try await store.exceptions().map(\.state), [.closed])
            _ = try await store.state([(slug, .init(stated, naming: [.exceptions]))], at: at(40))
            expect("an exception stated again keeps its time", try await store.exceptions().map(\.exception.at), [at(10)])
            _ = try await store.state([(slug, .init(.init(), naming: [.exceptions]))], at: at(50))
            expect("an empty list clears the exceptions", try await store.exceptions(), [])
            return violations
        }
    }
#endif
