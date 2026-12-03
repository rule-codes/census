import Cardinal
public import Census
import Census_SQL
public import ISO_9075_Call_Level_Interface
import SQL
public import Tagged

extension Census.Store {
    /// Stores `reading` as a new run that also holds every revision of `run`, or of the latest run, whose repository
    /// `reading` did not read: a run made after one repository was pushed, without reading the rest again. Nothing
    /// new is stored for a carried revision; it only joins the run. When `within` names the repositories the fleet
    /// holds now, a repository outside it is not carried: one archived, made private or renamed leaves the run. With
    /// no run stored, it is `reading` alone.
    public func ingest(
        _ reading: Census.Run.Reading,
        carrying run: Census.Run.ID?,
        within fleet: Swift.Set<Census.Repository.ID>? = nil
    ) async throws(ISO.`9075`.Error) -> Census.Run.Ingestion {
        try await database.write { connection throws(ISO.`9075`.Error) in
            let latest = try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }
            let carried = run?.underlying ?? latest
            let ingestion = try Self.ingest(reading, on: connection)
            guard let carried else { return ingestion }
            let read = Swift.Set(reading.revisions.map { $0.revision.repository.id.underlying.lowercased() })
            let kept = fleet.map { Swift.Set($0.map { $0.underlying.lowercased() }) }
            let repositories = Swift.Dictionary(
                try Census.Revision.Record.select { ($0.id, $0.repository) }.fetch.all(connection),
                uniquingKeysWith: { first, _ in first }
            )
            let members = try Census.Run.Member.where { $0.run.eq(carried) }.fetch.all(connection)
            let joining =
                members
                .filter { member in
                    let repository = (repositories[member.revision] ?? "").lowercased()
                    return !read.contains(repository) && kept.map { $0.contains(repository) } ?? true
                }
                .map { Census.Run.Member(run: ingestion.run, carrying: $0) }
            try Self.insert(joining, on: connection)
            return .init(run: ingestion.run, stored: ingestion.stored, known: ingestion.known + Cardinal(Swift.UInt(joining.count)))
        }
    }
}
