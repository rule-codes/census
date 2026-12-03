public import Census
public import Census_Reader
public import Tagged

extension Census.Server {
    /// Why a command did not do what it was asked.
    public enum Error: Swift.Error, Swift.Hashable, Swift.Sendable {
        /// What names the database is no PostgreSQL URL and no file path, or carries what it must not.
        case configuration(Swift.String)
        /// The database refused to open, to migrate or to answer.
        case database(Swift.String)
        /// The checkouts could not be read.
        case reader(Census.Reader.Error)
        /// The tables could not be read as a run.
        case tables(Swift.String)
        /// These repositories had uncommitted changes when they were read, so the reading is no fact of their
        /// commits and is not ingested.
        case dirty([Census.Repository.ID])
    }
}

extension Census.Server.Error: Swift.CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .configuration(let message): message
        case .database(let message): "the database failed: \(message)"
        case .reader(let error): "\(error)"
        case .tables(let message): "the tables are no run: \(message)"

        case .dirty(let repositories):
            "nothing was ingested: \(repositories.count) repositories have uncommitted changes: "
                + repositories.map(\.underlying).joined(separator: ", ")
        }
    }
}
