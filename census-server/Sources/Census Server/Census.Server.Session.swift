public import Cardinal
public import Census
import Census_Rules
import Census_Store
public import ISO_9075_Call_Level_Interface
import PostgreSQL
import SQL
import SQL_Migrations
import SQLite
public import Tagged

extension Census.Server {
    public struct Session: Swift.Sendable {
        let database: any ISO.`9075`.Database
        let closing: @Sendable () async -> Void
    }
}

extension Census.Server.Session {
    public init(
        _ database: Census.Server.Database,
        statements: Census.Server.Statements = .init(),
        say: @escaping @Sendable (Swift.String) -> Swift.Void = { _ in }
    ) async throws(Census.Server.Error) {
        switch database {
        case .postgreSQL(let configuration):
            let opened: PostgreSQL.Database
            do throws(PostgreSQL.Error) {
                opened = try PostgreSQL.Database(configuration: configuration, observer: statements.observer(say))
            } catch {
                throw .database("\(error)")
            }
            do throws(Census.Server.Error) {
                try await self.init(on: opened) { await opened.close() }
            } catch {
                await opened.close()
                throw error
            }

        case .sqlite(let path):
            let opened: SQLite.Database
            do throws(SQLite.Error) {
                opened = try SQLite.Database(path: path)
            } catch {
                throw .database("\(error)")
            }
            try await self.init(on: opened) { opened.close() }
        }
    }

    public init<Database: ISO.`9075`.Database>(
        on database: Database,
        closing: @escaping @Sendable () async -> Void = {}
    ) async throws(Census.Server.Error) {
        do throws(SQL.Migrator<Database>.Error) {
            try await Census.Store(database).install()
        } catch {
            throw .database("\(error)")
        }
        self.init(database: database, closing: closing)
    }

    public func close() async {
        await closing()
    }
}

extension Census.Server.Session {
    public func ingest(_ reading: Census.Run.Reading) async throws(Census.Server.Error) -> Census.Run.Ingestion {
        let dirty = reading.revisions.map(\.revision).filter(\.dirty).map(\.repository.id)
        guard dirty.isEmpty else { throw .dirty(dirty) }
        return try await Self.ingest(reading, into: database)
    }

    public func findings(
        of rules: [Census.Rule] = Census.Rule.allCases,
        in run: Census.Run.ID? = nil
    ) async throws(Census.Server.Error) -> [Census.Finding] {
        try await Self.findings(of: rules, in: run, on: database)
    }

    public func shapes(in run: Census.Run.ID? = nil) async throws(Census.Server.Error) -> Census.Shape.Rows {
        try await Self.shapes(in: run, on: database)
    }

    public func namesakes(in run: Census.Run.ID? = nil) async throws(Census.Server.Error) -> [Census.Namesake] {
        try await Self.namesakes(in: run, on: database)
    }

    public func roles(in run: Census.Run.ID? = nil) async throws(Census.Server.Error) -> [Census.Role] {
        try await Self.roles(in: run, on: database)
    }

    public func kinds(in run: Census.Run.ID? = nil) async throws(Census.Server.Error) -> [Census.Kind] {
        try await Self.kinds(in: run, on: database)
    }

    public func burdens(in run: Census.Run.ID? = nil) async throws(Census.Server.Error) -> [Census.Burden] {
        try await Self.burdens(in: run, on: database)
    }

    public func worklist(
        in run: Census.Run.ID? = nil
    ) async throws(Census.Server.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], worklist: Census.Worklist) {
        try await Self.worklist(in: run, on: database)
    }

    public func runs() async throws(Census.Server.Error) -> [Census.Run] {
        try await Self.runs(on: database)
    }

    public func tally() async throws(Census.Server.Error) -> Census.Tally {
        try await Self.tally(on: database)
    }

    public func place(_ listing: Census.Placement.Listing) async throws(Census.Server.Error) -> Cardinal {
        try await Self.place(listing, on: database)
    }

    public func placements() async throws(Census.Server.Error) -> [Census.Placement] {
        try await Self.placements(on: database)
    }
}

extension Census.Server.Session {
    static func ingest<Database: ISO.`9075`.Database>(
        _ reading: Census.Run.Reading,
        into database: Database
    ) async throws(Census.Server.Error) -> Census.Run.Ingestion {
        do throws(ISO.`9075`.Error) {
            return try await Census.Store(database).ingest(reading)
        } catch {
            throw .database("\(error)")
        }
    }

    static func findings<Database: ISO.`9075`.Database>(
        of rules: [Census.Rule],
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> [Census.Finding] {
        do throws(ISO.`9075`.Error) {
            return try await Census.Rules(database).findings(of: rules, in: run)
        } catch {
            throw .database("\(error)")
        }
    }

    static func shapes<Database: ISO.`9075`.Database>(
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> Census.Shape.Rows {
        do throws(ISO.`9075`.Error) {
            return try await Census.Rules(database).shapes(in: run)
        } catch {
            throw .database("\(error)")
        }
    }

    static func namesakes<Database: ISO.`9075`.Database>(
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> [Census.Namesake] {
        do throws(ISO.`9075`.Error) {
            return try await Census.Rules(database).namesakes(in: run)
        } catch {
            throw .database("\(error)")
        }
    }

    static func roles<Database: ISO.`9075`.Database>(
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> [Census.Role] {
        do throws(ISO.`9075`.Error) {
            return try await Census.Rules(database).roles(in: run)
        } catch {
            throw .database("\(error)")
        }
    }

    static func kinds<Database: ISO.`9075`.Database>(
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> [Census.Kind] {
        do throws(ISO.`9075`.Error) {
            return try await Census.Rules(database).kinds(in: run)
        } catch {
            throw .database("\(error)")
        }
    }

    static func burdens<Database: ISO.`9075`.Database>(
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> [Census.Burden] {
        do throws(ISO.`9075`.Error) {
            return try await Census.Rules(database).burdens(in: run)
        } catch {
            throw .database("\(error)")
        }
    }

    static func worklist<Database: ISO.`9075`.Database>(
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], worklist: Census.Worklist) {
        do throws(ISO.`9075`.Error) {
            let (findings, kinds, depths) = try await Census.Rules(database).worklist(in: run)
            let signals = run == nil ? try await Census.Store(database).signals() : []
            return (findings, kinds, Census.Worklist(findings, signals: signals, depths: depths))
        } catch {
            throw .database("\(error)")
        }
    }

    static func runs<Database: ISO.`9075`.Database>(on database: Database) async throws(Census.Server.Error) -> [Census.Run] {
        do throws(ISO.`9075`.Error) {
            return try await Census.Store(database).runs()
        } catch {
            throw .database("\(error)")
        }
    }

    static func place<Database: ISO.`9075`.Database>(
        _ listing: Census.Placement.Listing,
        on database: Database
    ) async throws(Census.Server.Error) -> Cardinal {
        do throws(ISO.`9075`.Error) {
            let placed = try await Census.Store(database).place(listing)
            _ = try await Census.Store(database).derive()
            return placed
        } catch {
            throw .database("\(error)")
        }
    }

    static func placements<Database: ISO.`9075`.Database>(on database: Database) async throws(Census.Server.Error) -> [Census.Placement] {
        do throws(ISO.`9075`.Error) {
            return try await Census.Store(database).placements()
        } catch {
            throw .database("\(error)")
        }
    }

    static func tally<Database: ISO.`9075`.Database>(on database: Database) async throws(Census.Server.Error) -> Census.Tally {
        do throws(ISO.`9075`.Error) {
            return try await Census.Store(database).tally()
        } catch {
            throw .database("\(error)")
        }
    }
}
