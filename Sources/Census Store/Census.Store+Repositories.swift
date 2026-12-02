public import Census
import Census_SQL
public import ISO_9075_Call_Level_Interface
import SQL
public import Tagged

extension Census.Store {
    /// The repositories `run`, or the latest run, read; none when no run is stored.
    public func repositories(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Repository.ID] {
        try await database.read { connection throws(ISO.`9075`.Error) in try Self.repositories(in: run, on: connection) }
    }

    /// The repositories `run`, or the latest run, read, each once.
    public static func repositories(
        in run: Census.Run.ID?,
        on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
    ) throws(ISO.`9075`.Error) -> [Census.Repository.ID] {
        let latest = try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
        guard let asked = run?.underlying ?? latest else { return [] }
        let members = Swift.Set(try Census.Run.Member.where { $0.run.eq(asked) }.select { $0.revision }.fetch.all(connection))
        let revisions = try Census.Revision.Record.select { ($0.id, $0.repository) }.fetch.all(connection)
        return revisions.filter { members.contains($0.0) }.map { Census.Repository.ID($0.1) }
    }
}
