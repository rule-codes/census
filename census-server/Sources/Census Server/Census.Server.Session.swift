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
    /// The census on one open database: its schema brought to the current version, the store and the rules over it.
    /// This is the composition: the one place that names a driver. The engine is chosen when a command runs, so the
    /// database is held as an existential, and each use opens it into the root's generic store.
    public struct Session: Swift.Sendable {
        let database: any ISO.`9075`.Database
        let closing: @Sendable () async -> Void
    }
}

extension Census.Server.Session {
    /// Opens `database` and runs the migrator on it. A SQLite file is created when there is none, and is opened on
    /// one connection: a command does one thing at a time, and a new database then is one file, with no
    /// write-ahead log beside it to copy along.
    public init(_ database: Census.Server.Database) async throws(Census.Server.Error) {
        switch database {
        case .postgreSQL(let configuration):
            let opened: PostgreSQL.Database
            do throws(PostgreSQL.Error) {
                opened = try PostgreSQL.Database(configuration: configuration)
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

    /// The census on a database that is open already, migrated here. `closing` runs when the session is closed.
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

    /// Closes the database the session opened.
    public func close() async {
        await closing()
    }
}

extension Census.Server.Session {
    /// Stores `reading` as one run, in one write. A reading that holds a repository with uncommitted changes is
    /// refused whole: what a command ingests is what is committed, so that a run can be read again.
    public func ingest(_ reading: Census.Run.Reading) async throws(Census.Server.Error) -> Census.Run.Ingestion {
        let dirty = reading.revisions.map(\.revision).filter(\.dirty).map(\.repository.id)
        guard dirty.isEmpty else { throw .dirty(dirty) }
        return try await Self.ingest(reading, into: database)
    }

    /// What `rules` find in `run`, or in the latest run when none is named.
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

    /// Every kind package of `run`, or of the latest run when none is named, and where it stands.
    public func kinds(in run: Census.Run.ID? = nil) async throws(Census.Server.Error) -> [Census.Kind] {
        try await Self.kinds(in: run, on: database)
    }

    /// What every rule finds in `run`, or in the latest run when none is named, and where its kinds stand, read in
    /// one transaction.
    public func worklist(
        in run: Census.Run.ID? = nil
    ) async throws(Census.Server.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], worklist: Census.Worklist) {
        try await Self.worklist(in: run, on: database)
    }

    /// The runs stored, oldest first.
    public func runs() async throws(Census.Server.Error) -> [Census.Run] {
        try await Self.runs(on: database)
    }

    /// How many rows of each kind are stored.
    public func tally() async throws(Census.Server.Error) -> Census.Tally {
        try await Self.tally(on: database)
    }

    /// Stores `listing` in the place of every placement held of the owners it names, and answers how many it wrote.
    public func place(_ listing: Census.Placement.Listing) async throws(Census.Server.Error) -> Cardinal {
        try await Self.place(listing, on: database)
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

    static func worklist<Database: ISO.`9075`.Database>(
        in run: Census.Run.ID?,
        on database: Database
    ) async throws(Census.Server.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], worklist: Census.Worklist) {
        do throws(ISO.`9075`.Error) {
            let (findings, kinds, depths) = try await Census.Rules(database).worklist(in: run)
            // WHY: signals are of the latest sweeps, so a work list of an earlier run has none.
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
            return try await Census.Store(database).place(listing)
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
