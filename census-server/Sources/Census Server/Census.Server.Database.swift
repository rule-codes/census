public import Census
import Environment
public import Path
public import PostgreSQL

extension Census.Server {
    /// The database a command works on: the one choice a leaf makes for its root.
    public enum Database: Swift.Hashable, Swift.Sendable {
        /// A PostgreSQL server: the production engine.
        case postgreSQL(PostgreSQL.Configuration)
        /// A SQLite file, created when there is none: one machine's own census.
        case sqlite(Path::Path)
    }
}

extension Census.Server.Database {
    /// The database `text` names: `postgres://user@host:port/database`, `postgres:///database` for the server on this
    /// machine, over its Unix-domain socket and as the user the process runs as (the way libpq reads a URL with no
    /// host), or else the path of a SQLite file. A
    /// PostgreSQL password is never part of the text, where a shell's history and a process list would keep it: it
    /// is `password`, which the caller reads from the environment.
    public init(_ text: Swift.String, password: Swift.String?) throws(Census.Server.Error) {
        guard text.hasPrefix("postgres://") || text.hasPrefix("postgresql://") else {
            do throws(Path::Path.Error) {
                self = .sqlite(try Path::Path(validating: text))
            } catch {
                throw .configuration("\(text) is no PostgreSQL URL and no path: \(error)")
            }
            return
        }
        var configuration: PostgreSQL.Configuration
        do throws(PostgreSQL.Configuration.Error) {
            configuration = try PostgreSQL.Configuration(url: text)
        } catch {
            throw .configuration("\(error)")
        }
        guard configuration.password == nil else {
            throw .configuration("the database URL holds a password: set POSTGRES_PASSWORD instead")
        }
        configuration.password = password
        self = .postgreSQL(configuration)
    }
}
