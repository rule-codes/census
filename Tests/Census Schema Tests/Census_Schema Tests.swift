#if Schema
    import Census_Schema
    import File_System
    import ISO_9075_Information_Schema
    import SQL
    import SQL_Macros
    import SQL_Migrations
    import SQL_Test_Support
    import SQLite
    import Testing

    @Suite(.timeLimit(.minutes(1))) struct `Census_Schema Tests` {
        @Test func `the migrator holds one migration per version, in order`() {
            #expect(Census_Schema::Census_Schema.migrator(for: SQLite.Database.self).names == ["Census 1", "Census 2", "Census 3", "Census 4", "Census 5", "Census 6", "Census 7", "Census 8", "Census 9", "Census 10", "Census 11", "Census 12", "Census 13", "Census 14", "Census 15"])
        }

        /// The tables and columns a fresh SQLite database holds, against `__Snapshots__/schema.txt`. A change of schema
        /// re-records the file: the test writes what it found and fails once, and the file is committed with the change.
        @Test func `a fresh SQLite database holds the recorded schema`() async throws {
            let database = try SQLite.Database()
            try await Census_Schema::Census_Schema.migrator().migrate(database)
            let schema = try await database.schema()
            let snapshot = File.Path("\(Self.root)/Tests/Census Schema Tests/__Snapshots__/schema.txt")
            let recorded = Self.text(at: snapshot) ?? ""
            let violations = SQL_Test_Support::Laws.violations(of: schema, snapshot: recorded, ignoring: ["_sql_migrations"])
            if !violations.isEmpty {
                try File(snapshot).write.atomic(ISO.`9075`.Schema(tables: schema.tables.filter { $0.name != "_sql_migrations" }).description)
            }
            #expect(violations.isEmpty, "the schema changed: __Snapshots__/schema.txt is re-recorded; commit it")
        }

        /// Each migration's rendered statements, by their SHA-256, against `Migrations.lock`: a migration never changes
        /// once it is locked, and every migration the migrator runs is locked, in its order.
        @Test func `the lock names every migration in the order it runs, and none has changed since`() async throws {
            let locked = try #require(Self.text(at: File.Path("\(Self.root)/Sources/Census Schema/Migrations.lock")))
            let migrator = Census_Schema::Census_Schema.migrator(for: SQL.Recording.self)
            let violations = try await SQL_Test_Support::Laws.violations(of: migrator, locked: locked)
            let lock = try await SQL_Test_Support::Laws.lock(of: migrator)
            #expect(violations.isEmpty, "Migrations.lock should read:\n\(lock)")
        }

        /// What the rules' read plans need: a dependency is found by the repository it names, and a target's
        /// declarations are found by the index, which then reads each row for the columns it does not hold.
        @Test func `the indexes the rules' plans rest on hold their columns`() async throws {
            let database = try SQLite.Database()
            try await Census_Schema::Census_Schema.migrator().migrate(database)
            let columns = try await database.read { connection in
                try #sql(
                    """
                    SELECT "name" || ': ' || "sql" FROM "sqlite_master"
                    WHERE "name" IN ('packageDependenciesRepository', 'declarationsTarget') ORDER BY 1
                    """,
                    as: Swift.String.self
                )
                .fetch.all(connection)
            }
            #expect(columns.count == 2)
            #expect(columns.first?.hasSuffix(#"("revision", "package", "target")"#) == true)
            #expect(columns.last?.hasSuffix(#"ON "packageDependencies" ("repository")"#) == true)
        }

        @Test func `migrating twice changes nothing`() async throws {
            let database = try SQLite.Database()
            try await Census_Schema::Census_Schema.migrator().migrate(database)
            try await Census_Schema::Census_Schema.migrator().migrate(database)
        }

        /// The repository's root, three directories up from this file.
        static var root: Swift.String {
            Swift.String(#filePath).split(separator: "/", omittingEmptySubsequences: false).dropLast(3).joined(separator: "/")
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
#endif
