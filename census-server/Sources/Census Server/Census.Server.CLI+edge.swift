import Async_Fanout
import Census
import Census_Reader
import Command
import Console
import Environment
import File_System
import Thread

/// What every subcommand does at the edge: it reads the environment, resolves a path, and says what went wrong.
extension Census.Server.CLI {
    /// The address `path` on the site of the instance that runs census, which `CENSUS_SITE` names, such as
    /// `https://census.example`; empty when `CENSUS_SITE` is not set.
    static func site(_ path: Swift.String) -> Swift.String {
        guard let site = Environment.read("CENSUS_SITE"), !site.isEmpty else { return "" }
        return (site.hasSuffix("/") ? site : site + "/") + path
    }

    /// Says `text` on standard error, where it stays out of what standard output answers.
    static func say(_ text: Swift.String) {
        Console.Output.error("census: \(text)\n")
    }

    /// Says `error` on standard error and gives the exit a failed command takes: 1, with nothing more printed.
    static func failure(_ error: Census.Server.Error) -> Command::Command.Error {
        say("\(error)")
        return .exit(code: 1)
    }

    /// Opens the database `text` names, with the PostgreSQL password the environment holds: `DATABASE_PASSWORD`, or
    /// else `POSTGRES_PASSWORD`.
    static func session(_ text: Swift.String) async throws(Census.Server.Error) -> Census.Server.Session {
        let password = Environment.read("DATABASE_PASSWORD") ?? Environment.read("POSTGRES_PASSWORD")
        return try await Census.Server.Session(try Census.Server.Database(text, password: password))
    }

    /// `text` as the canonical path of a directory that exists, or of one made here when `creating`.
    static func directory(_ text: Swift.String, option: Swift.String, creating: Swift.Bool = false) throws(Census.Server.Error) -> File.Path {
        let path: File.Path
        do throws(File.Path.Error) {
            path = try File.Path(text)
        } catch {
            throw .configuration("\(option) \(text) is not a path: \(error)")
        }
        if creating {
            do throws(File.System.Create.Directory.Error) {
                try File.Directory(path).create.recursive()
            } catch {
                throw .configuration("cannot create \(option) \(text): \(error)")
            }
        }
        do throws(File.System.Canonical.Error) {
            return try File.System.Canonical.resolve(path)
        } catch {
            throw .configuration("cannot resolve \(option) \(text): \(error)")
        }
    }

    /// The roster a command names: the repositories of `control` with those of `accounts`, when a control organization is
    /// given, then the repositories given as arguments, then those the file lists.
    static func roster(
        control: Swift.String,
        accounts: [Swift.String],
        names: [Swift.String],
        file: Swift.String
    ) async throws(Census.Server.Error) -> Census.Reader.Roster {
        let named = try await roster(names: names, file: file)
        guard !control.isEmpty else { return named }
        let fleet = try await Census.Server.Fleet.roster(
            control: .init(control),
            accounts: accounts.map { .init($0) },
            token: try Census.Server.Token.read(),
            progress: say
        )
        return fleet + named
    }

    /// The roster a command names: the repositories given as arguments, then those the file lists. The file is read
    /// on a thread made for it.
    static func roster(names: [Swift.String], file: Swift.String) async throws(Census.Server.Error) -> Census.Reader.Roster {
        do throws(Census.Reader.Error) {
            let named = try Census.Reader.Roster(names: names)
            guard !file.isEmpty else { return named }
            let path: File.Path
            do throws(File.Path.Error) {
                path = try File.Path(file)
            } catch {
                throw .filesystem("--roster \(file) is not a path: \(error)")
            }
            do throws(Either<Thread.Pool.Error, Census.Reader.Error>) {
                return named + (try await Thread.Pool.shared.run { () throws(Census.Reader.Error) in try Census.Reader.Roster(file: path) })
            } catch {
                switch error {
                case .left(let pool): throw .filesystem("cannot read the roster \(file): \(pool)")
                case .right(let reader): throw reader
                }
            }
        } catch {
            throw .reader(error)
        }
    }

    /// Keeps `git` from asking at a terminal, where a private repository would wait for a password for ever, and
    /// from taking a checkout's optional index lock, so a checkout another process works in is left alone.
    static func quiet() {
        for name in ["GIT_TERMINAL_PROMPT", "GIT_OPTIONAL_LOCKS"] {
            do throws(POSIX.Kernel.Environment.Error) {
                try Environment.write(name, to: "0")
            } catch {}
        }
    }

    /// The directory manifests are evaluated in when a command names none: one of this second, under `TMPDIR`.
    static func scratch(at seconds: Swift.Int64) -> Swift.String {
        "\(Environment.read("TMPDIR") ?? "/tmp")/census-scratch-\(seconds)"
    }
}
