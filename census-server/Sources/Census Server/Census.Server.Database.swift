public import Census
import Environment
import ISO_9945_Kernel_Identity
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
    /// machine as the user the process runs as, or else the path of a SQLite file. A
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
        let url = try Self.local(text)
        var configuration: PostgreSQL.Configuration
        do throws(PostgreSQL.Configuration.Error) {
            configuration = try PostgreSQL.Configuration(url: url)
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

extension Census.Server.Database {
    /// `text` with a server named: `postgres:///census` names the server on this machine, as the user the process
    /// runs as, the way libpq reads it. A stand-in until issue 1 of the postgresql package, which reads it and
    /// connects over the Unix-domain socket: until then it connects over TCP to `localhost`, where Homebrew's server
    /// trusts the local user as it does on the socket.
    static func local(_ text: Swift.String) throws(Census.Server.Error) -> Swift.String {
        guard let range = text.firstRange(of: ":///") else { return text }
        let user = try Self.user()
        return text[..<range.lowerBound] + "://" + user + "@localhost/" + text[range.upperBound...]
    }
}

extension Census.Server.Database {
    /// The name of the user the process runs as: USER when it is set, or else the account name of the process's real
    /// user id in the system's user database, as in a container that sets no USER.
    static func user() throws(Census.Server.Error) -> Swift.String {
        if let user = Environment.read("USER"), !user.isEmpty { return user }
        let id = ISO.`9945`.Kernel.User.Real.id()
        let entry: ISO.`9945`.Kernel.User.Database.Entry?
        do throws(ISO.`9945`.Kernel.User.Database.Error) {
            entry = try ISO.`9945`.Kernel.User.Database.find(uid: id)
        } catch {
            throw .configuration("USER is not set, and the user database cannot be read: \(error)")
        }
        guard let name = entry?.name, !name.isEmpty else {
            throw .configuration("USER is not set, and the user database names no user \(id)")
        }
        return name
    }
}
