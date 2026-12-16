import Census
import Census_Store
import Census_Test_Support
import Environment
import File_System
import File_System_Test_Support
import PostgreSQL
import PostgreSQL_Test_Support
import SQLite
import Testing

/// The store's and the rules' laws on the engines a command opens: a SQLite file, and PostgreSQL. The laws are the
/// root's own functions, so the same code is asked of each engine.
@Suite(.timeLimit(.minutes(1))) struct `Census.Laws on a SQLite file` {
    @Test func `the store and its rules keep their laws`() async throws {
        try await File.Directory.temporary { scratch in
            let database = try SQLite.Database(path: File.Path("\(scratch.path.string)/census.sqlite"))
            #expect(try await Census.Laws.violations(of: database) == [])
            database.close()
        }
    }

    @Test func `the rules keep each law, and leave no row`() async throws {
        try await File.Directory.temporary { scratch in
            let database = try SQLite.Database(path: File.Path("\(scratch.path.string)/census.sqlite"))
            try await Census.Store(database).install()
            for law in Census.Laws.Case.all {
                #expect(try await Census.Laws.violations(of: law, on: database) == [])
            }
            #expect(try await Census.Laws.namesakes(on: database) == [])
        #expect(try await Census.Laws.roles(on: database) == [])
        #expect(try await Census.Laws.interface(on: database) == [])
        #expect(try await Census.Laws.reports(on: database) == [])
            #expect(try await Census.Laws.roles(on: database) == [])
            #expect(try await Census.Laws.interface(on: database) == [])
            #expect(try await Census.Laws.reports(on: database) == [])
            #expect(try await Census.Laws.shapes(on: database) == [])
            #expect(try await Census.Laws.locks(on: database) == [])
            #expect(try await Census.Store(database).tally() == Census.Tally())
            database.close()
        }
    }
}

/// Whether a PostgreSQL server is named for this run: `POSTGRES_HOST`, with `POSTGRES_PORT`, `POSTGRES_USER`,
/// `POSTGRES_PASSWORD` and `POSTGRES_DB` as swift-postgresql's own tests read them. Without it the suites below are
/// skipped, and say so: a green run without a server says nothing about PostgreSQL.
let postgreSQL = Environment.read("POSTGRES_HOST") != nil

/// Each suite gets a database of its own, made and dropped by swift-postgresql's test scope.
@Suite(
    .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
    .postgreSQL(configuration: .test, setUp: []),
    .timeLimit(.minutes(1))
)
struct `Census.Laws on PostgreSQL: the store` {
    @Test func `the store and its rules keep their laws`() async throws {
        #expect(try await Census.Laws.violations(of: PostgreSQL.Test.Database.database) == [])
    }
}

@Suite(
    .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
    .postgreSQL(configuration: .test, setUp: []),
    .timeLimit(.minutes(1))
)
struct `Census.Laws on PostgreSQL: the exceptions` {
    @Test func `an excepted check passes only with an exception whose issue is open`() async throws {
        #expect(try await Census.Laws.exceptions(on: PostgreSQL.Test.Database.database) == [])
    }
}

@Suite(
    .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
    .postgreSQL(configuration: .test, setUp: []),
    .serialized,
    .timeLimit(.minutes(1))
)
struct `Census.Laws on PostgreSQL: the rules` {
    @Test(arguments: Census.Laws.Case.all)
    func `the rules keep each law`(_ law: Census.Laws.Case) async throws {
        let database = PostgreSQL.Test.Database.database
        try await Census.Store(database).install()
        #expect(try await Census.Laws.violations(of: law, on: database) == [])
        #expect(try await Census.Store(database).tally() == Census.Tally())
    }

    @Test func `the namesakes keep their law`() async throws {
        let database = PostgreSQL.Test.Database.database
        try await Census.Store(database).install()
        #expect(try await Census.Laws.namesakes(on: database) == [])
        #expect(try await Census.Laws.roles(on: database) == [])
        #expect(try await Census.Laws.interface(on: database) == [])
        #expect(try await Census.Laws.reports(on: database) == [])
        #expect(try await Census.Laws.shapes(on: database) == [])
        #expect(try await Census.Laws.locks(on: database) == [])
        #expect(try await Census.Store(database).tally() == Census.Tally())
    }
}

@Suite(
    .enabled(if: postgreSQL, "POSTGRES_HOST is not set: no PostgreSQL server to ask"),
    .postgreSQL(configuration: .test, setUp: []),
    .timeLimit(.minutes(1))
)
struct `Census.Laws on PostgreSQL: growth` {
    @Test func `the sweep post's reads return no more rows when unrelated rows are added`() async throws {
        try await Census.Store(PostgreSQL.Test.Database.database).install()
        #expect(try await Census.Laws.growth(on: PostgreSQL.Test.Database.database) == [])
    }
}
