public import Async_Fanout
public import Census
import Census_Inventory
public import Census_Reader
public import File_System
import Thread_Pool
public import Time

extension Census.Server {
    /// Where a run's reading comes from.
    public enum Source: Swift.Hashable, Swift.Sendable {
        /// The fleet at its pushed heads: the roster's repositories, fetched into the cache and read there.
        case heads(Census.Reader.Cache, Census.Reader.Roster)
        /// A directory of checkouts as they are, but for the path prefixes excluded.
        case checkouts(root: File.Path, excluded: [Swift.String])
        /// A run written earlier as the sixteen JSON tables.
        case tables(File.Path)
    }
}

extension Census.Server.Source {
    /// Reads the source as a run named `name`, read at `at`. Manifests are evaluated in `scratch`, which is created
    /// when missing; no checkout is written to. `fanout` says how many repositories are fetched, manifests evaluated
    /// and files parsed at once.
    public func reading(
        name: Swift.String,
        at: Time.Instant,
        scratch: Swift.String,
        fanout: Async.Fanout,
        progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
    ) async throws(Census.Server.Error) -> Census.Run.Reading {
        switch self {
        case .heads(let cache, let roster):
            do throws(Census.Reader.Error) {
                _ = try await cache.fetch(roster, fanout: fanout, progress: progress)
            } catch {
                throw .reader(error)
            }
            let checkouts = Self.checkouts(root: cache.directory, excluded: cache.strays(beyond: roster))
            return try await checkouts.reading(name: name, at: at, scratch: scratch, fanout: fanout, progress: progress)

        case .checkouts(let root, let excluded):
            do throws(Census.Reader.Error) {
                let (reading, summary) = try await Census.Reader.reading(
                    .init(root: root.string, output: scratch, excluded: excluded, fanout: fanout),
                    name: name,
                    at: at,
                    progress: progress
                )
                progress(summary.description)
                return reading
            } catch {
                throw .reader(error)
            }

        case .tables(let directory):
            do throws(Either<Kernel.Thread.Pool.Error, Census.Inventory.Error>) {
                return try await Kernel.Thread.Pool.shared.run { () throws(Census.Inventory.Error) in
                    try Census.Run.Reading(Census.Inventory.Tables(directory: directory), name: name, at: at)
                }
            } catch {
                throw .tables("\(error)")
            }
        }
    }
}
