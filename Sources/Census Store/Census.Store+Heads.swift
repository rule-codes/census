public import Census
import Census_SQL
public import ISO_9075_Call_Level_Interface
import SQL
public import Tagged

extension Census.Store {
    /// The head the latest run holds of each repository: the commit of its clean revision that this reader's version
    /// read. A repository the run holds only dirty, or as another version read it, has none, so it is read again.
    public func heads() async throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
        try await database.read { connection throws(ISO.`9075`.Error) in try Self.heads(on: connection) }
    }

    public static func heads(
        on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
    ) throws(ISO.`9075`.Error) -> [Census.Repository.ID: Swift.String] {
        guard let latest = try Census.Run.Record.select({ $0.id.max() }).fetch.one(connection).flatMap({ $0 }) else { return [:] }
        let members = Swift.Set(try Census.Run.Member.where { $0.run.eq(latest) }.select { $0.revision }.fetch.all(connection))
        let revisions = try Census.Revision.Record
            .where { !$0.dirty && $0.reader.eq(Census.Revision.Facts.version) }
            .select { ($0.id, $0.repository, $0.head) }
            .fetch.all(connection)
        var heads: [Census.Repository.ID: Swift.String] = [:]
        for (id, repository, head) in revisions where members.contains(id) {
            heads[Census.Repository.ID(repository)] = head
        }
        return heads
    }
}
