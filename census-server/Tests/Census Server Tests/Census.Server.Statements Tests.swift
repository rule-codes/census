import Census
import ISO_9075_Call_Level_Interface
import PostgreSQL
import PostgreSQL_Test_Support
import SQL
import Synchronization
import Testing

@testable import Census_Server

extension Census.Server.Statements {
    @Suite struct Unit {
        @Test func `a statement under both limits gives no line`() {
            let statements = Census.Server.Statements(time: .seconds(1), rows: 100)
            #expect(statements.line(SQL.Observation(statement: "SELECT 1", rows: 1, duration: .milliseconds(5))) == nil)
        }

        @Test func `a long statement gives its time, rows and first words on one line`() {
            let statements = Census.Server.Statements(time: .seconds(1), rows: 100)
            let observation = SQL.Observation(statement: "SELECT *\n    FROM \"runs\"", rows: 3, duration: .milliseconds(1250))
            #expect(statements.line(observation) == #"statement took 1250 ms, 3 rows: SELECT * FROM "runs""#)
        }

        @Test func `a statement over the row count gives a line`() {
            let statements = Census.Server.Statements(time: .seconds(1), rows: 100)
            let observation = SQL.Observation(statement: "SELECT 1", rows: 100, duration: .milliseconds(2))
            #expect(statements.line(observation) == "statement took 2 ms, 100 rows: SELECT 1")
        }

        @Test func `a failed statement gives a line with its failure, under both limits`() {
            let statements = Census.Server.Statements(time: .seconds(1), rows: 100)
            let observation = SQL.Observation(statement: "SELECT 1", rows: 0, duration: .milliseconds(2), failure: "boom")
            #expect(statements.line(observation) == "statement failed after 2 ms: SELECT 1: boom")
        }

        @Test func `a long text is cut`() {
            let text = Census.Server.Statements.text(Swift.String(repeating: "a ", count: 200), limit: 10)
            #expect(text == "a a a a a " + "…")
        }
    }

}

extension Census.Server.Statements {
    @Suite(
        .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
        .serialized,
        .postgreSQL(configuration: .test, setUp: []),
        .timeLimit(.minutes(1))
    )
    struct Integration {
        @Test func `a session logs the statements over its limits, and no other`() async throws {
            let said = Mutex<[Swift.String]>([])
            let configuration = PostgreSQL.Test.Database.database.configuration
            let session = try await Census.Server.Session(
                .postgreSQL(configuration),
                statements: Census.Server.Statements(time: .zero, rows: 0),
                say: { line in said.withLock { $0.append(line) } }
            )
            _ = try await session.runs()
            await session.close()
            let lines = said.withLock { $0 }
            #expect(!lines.isEmpty)
            #expect(lines.allSatisfy { $0.hasPrefix("statement took ") })

            let quiet = Mutex<[Swift.String]>([])
            let again = try await Census.Server.Session(
                .postgreSQL(configuration),
                statements: Census.Server.Statements(time: .seconds(60), rows: 1_000_000),
                say: { line in quiet.withLock { $0.append(line) } }
            )
            _ = try await again.runs()
            await again.close()
            #expect(quiet.withLock { $0 } == [])
        }

        @Test func `a failed statement is logged with its failure`() async throws {
            let said = Mutex<[Swift.String]>([])
            let statements = Census.Server.Statements(time: .seconds(60), rows: 1_000_000)
            let database = try PostgreSQL.Database(
                configuration: PostgreSQL.Test.Database.database.configuration,
                observer: statements.observer { line in said.withLock { $0.append(line) } }
            )
            await #expect(throws: (any Swift.Error).self) {
                try await database.read { connection throws(ISO.`9075`.Error) in
                    _ = try connection.execute(#"SELECT * FROM "no such table""#)
                }
            }
            await database.close()
            let lines = said.withLock { $0 }
            #expect(lines.count == 1)
            #expect(lines.first?.hasPrefix(#"statement failed after "#) == true)
            #expect(lines.first?.contains("no such table") == true)
        }

        @Test func `a statement that runs out of time is logged as failed`() async throws {
            let said = Mutex<[Swift.String]>([])
            let statements = Census.Server.Statements(time: .seconds(60), rows: 1_000_000)
            var configuration = PostgreSQL.Test.Database.database.configuration
            configuration.timeout.statement = .seconds(1)
            let database = try PostgreSQL.Database(
                configuration: configuration,
                observer: statements.observer { line in said.withLock { $0.append(line) } }
            )
            await #expect(throws: (any Swift.Error).self) {
                try await database.read { connection throws(ISO.`9075`.Error) in
                    _ = try connection.execute("SELECT pg_sleep(5)")
                }
            }
            await database.close()
            let lines = said.withLock { $0 }
            #expect(lines.count == 1)
            #expect(lines.first?.hasPrefix("statement failed after ") == true)
            #expect(lines.first?.contains("pg_sleep") == true)
        }
    }
}
