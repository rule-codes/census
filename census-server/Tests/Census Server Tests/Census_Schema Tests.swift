import Census_Schema
import Environment
import File_System
import PostgreSQL
import PostgreSQL_Test_Support
import SQL
import SQL_Macros
import SQL_Migrations
import Testing

/// The schema a fresh PostgreSQL database holds, against `__Snapshots__/schema.postgresql.txt`: its columns, indexes
/// and constraints, each a line, in the order of their bytes. A change of schema re-records the file: the test writes
/// what it found and fails once, and the file is committed with the change. The root holds SQLite's.
///
/// A column's line says whether it is `NOT NULL`, and that is the one place the snapshot says so. PostgreSQL 18 also
/// lists each `NOT NULL` as a named constraint in `pg_constraint`, which earlier versions do not: those rows are left
/// out, so the snapshot is the same on every version.
@Suite(
    .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
    .postgreSQL(configuration: .test, setUp: []),
    .timeLimit(.minutes(1))
)
struct `Census_Schema on PostgreSQL` {
    @Test func `a fresh PostgreSQL database holds the recorded schema`() async throws {
        let database = PostgreSQL.Test.Database.database
        try await Census_Schema::Census_Schema.migrator().migrate(database)
        let rows = try await database.read { connection in
            try #sql(
                """
                SELECT 'column ' || c.table_name || ' ' || LPAD(CAST(c.ordinal_position AS TEXT), 3, '0') || ' '
                    || c.column_name || ' ' || c.data_type
                    || CASE WHEN c.is_nullable = 'NO' THEN ' NOT NULL' ELSE '' END
                    || COALESCE(' DEFAULT ' || c.column_default, '')
                FROM information_schema.columns c
                WHERE c.table_schema = current_schema() AND LEFT(c.table_name, 5) <> '_sql_'
                UNION ALL
                SELECT 'index ' || i.indexname || ' ' || i.indexdef FROM pg_indexes i
                WHERE i.schemaname = current_schema() AND LEFT(i.tablename, 5) <> '_sql_'
                UNION ALL
                SELECT 'constraint ' || t.relname || ' ' || o.conname || ' ' || pg_get_constraintdef(o.oid)
                FROM pg_constraint o JOIN pg_class t ON t.oid = o.conrelid
                WHERE t.relnamespace = CAST(current_schema() AS regnamespace) AND LEFT(t.relname, 5) <> '_sql_'
                    AND o.contype <> 'n'
                """,
                as: Swift.String.self
            )
            .fetch.all(connection)
        }
        let schema = rows.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.joined(separator: "\n") + "\n"
        let root = Swift.String(#filePath).split(separator: "/", omittingEmptySubsequences: false).dropLast().joined(separator: "/")
        let snapshot = File.Path("\(root)/__Snapshots__/schema.postgresql.txt")
        let recorded = Self.text(at: snapshot)
        if recorded != schema { try File(snapshot).write.atomic(schema) }
        #expect(recorded == schema, "the schema changed: __Snapshots__/schema.postgresql.txt is re-recorded; commit it")
    }

    /// The text of the file at `path`; none when it cannot be read.
    static func text(at path: File.Path) -> Swift.String? {
        do throws(Either<File.System.Read.Full.Error, Never>) {
            return try File(path).read.full { view in
                var storage = [Swift.UInt8]()
                storage.reserveCapacity(view.count)
                for index in view.indices { storage.append(view[index].bitPattern) }
                return Swift.String(decoding: storage, as: Swift.UTF8.self)
            }
        } catch {
            return nil
        }
    }
}
