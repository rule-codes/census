import Census
import Census_Rules
import Census_Store
import Census_Test_Support
import Git
import ISO_9075_Call_Level_Interface
import PostgreSQL
import PostgreSQL_Test_Support
import Synchronization
import Tagged
import Testing

@Suite(
    .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
    .postgreSQL(configuration: .test, setUp: []),
    .timeLimit(.minutes(1))
)
struct `Isolation Tests` {
    static let alpha: Census.Repository.ID = "isolation/alpha"
    static let beta: Census.Repository.ID = "isolation/beta"
    static let head = Git.Object.ID.invented(401)

    @Test func `a census read runs at REPEATABLE READ`() async throws {
        #expect(try await Self.isolation(of: PostgreSQL.Test.Database.database) == [.text("repeatable read")])
    }

    @Test func `a read after a write answers what the write stored`() async throws {
        let store = Census.Store(PostgreSQL.Test.Database.database)
        try await store.install()
        _ = try await store.record(
            .invented(at: 1_000, checks: [(Self.alpha, Self.head, .green), (Self.beta, Self.head, .red)], lint: [(Self.alpha, Self.head, .swiftLinter, 3)])
        )
        let checks = try await store.checks()
        #expect(checks.map(\.repository) == [Self.alpha, Self.beta])
        #expect(checks.map(\.state) == [.green, .red])
        #expect(try await store.lint(repository: Self.alpha).map(\.findings) == [3])
        #expect(try await store.sweeps().count == 1)
    }

    @Test func `a write that commits while a read runs stays out of that read`() async throws {
        let database = PostgreSQL.Test.Database.database
        let store = Census.Store(database)
        try await store.install()
        _ = try await store.record(.invented(at: 1_000, checks: [(Self.alpha, Self.head, .green)]))
        let moment = Moment()
        async let read = Self.twice(on: database, moment)
        var polls = 0
        while !moment.taken.load(ordering: .acquiring), polls < 3_000 {
            try await Task.sleep(for: .milliseconds(10))
            polls += 1
        }
        _ = try await store.record(.invented(at: 2_000, checks: [(Self.beta, Self.head, .red)]))
        moment.written.store(true, ordering: .releasing)
        let seen = try await read
        #expect(seen.written, "the write committed before the read's second statement")
        #expect(seen.before.map(\.repository) == [Self.alpha])
        #expect(seen.after == seen.before)
        #expect(try await store.checks().map(\.repository) == [Self.alpha, Self.beta])
    }

    @Test func `a read inside a write sees the write`() async throws {
        let database = PostgreSQL.Test.Database.database
        try await Census.Store(database).install()
        let sweep = Census.Sweep.invented(at: 1_000, checks: [(Self.alpha, Self.head, .green)], lint: [(Self.alpha, Self.head, .swiftLinter, 2)])
        let seen = try await Self.writing(sweep, on: database)
        #expect(seen.checks.map(\.repository) == [Self.alpha])
        #expect(seen.lint.map(\.findings) == [2])
        #expect(try await Census.Store(database).checks() == seen.checks)
    }
}

extension `Isolation Tests` {
    final class Moment: Sendable {
        let taken = Atomic<Bool>(false)
        let written = Atomic<Bool>(false)
    }

    struct Twice: Sendable {
        let before: [Census.Check]
        let after: [Census.Check]
        let written: Bool
    }

    struct Seen: Sendable {
        let checks: [Census.Check]
        let lint: [Census.Lint]
    }

    static func isolation<Database: ISO.`9075`.Database>(
        of database: Database
    ) async throws(ISO.`9075`.Error) -> [ISO.`9075`.Value] {
        try await database.read { connection throws(ISO.`9075`.Error) -> [ISO.`9075`.Value] in
            try connection.fetchAll("SHOW transaction_isolation") { row throws(ISO.`9075`.Error) in try row.value(at: 0) }
        }
    }

    static func twice<Database: ISO.`9075`.Database>(
        on database: Database,
        _ moment: Moment
    ) async throws(ISO.`9075`.Error) -> Twice {
        try await database.read { connection throws(ISO.`9075`.Error) -> Twice in
            let before = try Census.Query.Checks(repository: nil, kind: nil, state: nil).run(connection)
            moment.taken.store(true, ordering: .releasing)
            var waits = 0
            while !moment.written.load(ordering: .acquiring), waits < 600 {
                _ = try connection.fetchAll("SELECT pg_sleep(0.05)") { _ throws(ISO.`9075`.Error) in () }
                waits += 1
            }
            let written = moment.written.load(ordering: .acquiring)
            let after = try Census.Query.Checks(repository: nil, kind: nil, state: nil).run(connection)
            return Twice(before: before, after: after, written: written)
        }
    }

    static func writing<Database: ISO.`9075`.Database>(
        _ sweep: Census.Sweep,
        on database: Database
    ) async throws(ISO.`9075`.Error) -> Seen {
        try await database.write { connection throws(ISO.`9075`.Error) -> Seen in
            _ = try Census.Query.Sweeping(
                sweep,
                sweeps: Census.Store<Database>.Kept.sweeps,
                summaries: Census.Store<Database>.Kept.summaries
            ).run(connection)
            return Seen(
                checks: try Census.Query.Checks(repository: nil, kind: nil, state: nil).run(connection),
                lint: try Census.Query.Lints(repository: nil, tool: nil).run(connection)
            )
        }
    }
}
