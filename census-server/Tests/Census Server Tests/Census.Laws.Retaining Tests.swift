import Census
import Census_Store
import Census_Test_Support
import PostgreSQL
import PostgreSQL_Test_Support
import Testing

@Suite(
    .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
    .postgreSQL(configuration: .test, setUp: []),
    .timeLimit(.minutes(1))
)
struct `Census.Laws on PostgreSQL: retaining` {
    @Test func `the removal of superseded results keeps what the loop it replaced kept`() async throws {
        #expect(try await Census.Laws.retaining(on: PostgreSQL.Test.Database.database) == [])
    }
}
