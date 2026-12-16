import Async_Fanout
import Cardinal
import Census
import Census_Reader
import Command
import Console
import Environment
import File_System
import Thread

extension Census.Server.CLI {
    static func site(_ path: Swift.String) -> Swift.String {
        guard let site = Environment.read("CENSUS_SITE"), !site.isEmpty else { return "" }
        return (site.hasSuffix("/") ? site : site + "/") + path
    }

    static func say(_ text: Swift.String) {
        Console.Output.error("census: \(text)\n")
    }

    static func failure(_ error: Census.Server.Error) -> Command::Command.Error {
        say("\(error)")
        return .exit(code: 1)
    }

    static func session(_ text: Swift.String) async throws(Census.Server.Error) -> Census.Server.Session {
        let password = Environment.read("DATABASE_PASSWORD") ?? Environment.read("POSTGRES_PASSWORD")
        return try await Census.Server.Session(
            try Census.Server.Database(text, password: password),
            statements: statements(),
            say: { say($0) }
        )
    }

    static func statements() -> Census.Server.Statements {
        var statements = Census.Server.Statements()
        if let text = Environment.read("CENSUS_STATEMENT_MILLISECONDS"), let milliseconds = Swift.Int64(text) {
            statements.time = .milliseconds(milliseconds)
        }
        if let text = Environment.read("CENSUS_STATEMENT_ROWS"), let rows = Swift.UInt(text) {
            statements.rows = Cardinal(rows)
        }
        return statements
    }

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

    static func quiet() {
        for name in ["GIT_TERMINAL_PROMPT", "GIT_OPTIONAL_LOCKS"] {
            do throws(Kernel.Environment.Error) {
                try Environment.write(name, to: "0")
            } catch {}
        }
    }

    static func scratch(at seconds: Swift.Int64) -> Swift.String {
        "\(Environment.read("TMPDIR") ?? "/tmp")/census-scratch-\(seconds)"
    }
}
