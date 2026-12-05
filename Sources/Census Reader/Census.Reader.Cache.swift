#if Reader
    public import Async_Fanout
    internal import Cardinal
    public import Census
    public import File_System
    internal import Git
    internal import GitHub
    internal import Path
    internal import Tagged

    extension Census.Reader {
        /// A directory of plain shallow clones, one per repository at `<directory>/<owner>/<name>`, each at the head of
        /// its remote's default branch: the fleet as it is pushed, whatever a working checkout elsewhere holds. Nothing
        /// outside the directory is written.
        public struct Cache: Swift.Hashable, Swift.Sendable {
            public var directory: File.Path
            /// What a repository's remote is spelled with before `<owner>/<name>.git`.
            public var remote: Swift.String

            public init(directory: File.Path, remote: Swift.String = "https://github.com/") {
                self.directory = directory
                self.remote = remote
            }
        }
    }

    extension Census.Reader.Cache {
        /// Brings the clone of every repository of `roster` to the head its remote has now: a repository without a clone
        /// is cloned at depth 1, and one with a clone is fetched and fast-forwarded on the branch it was cloned at. A
        /// clone that cannot fast-forward is left as it was and said. Every repository is tried before anything is
        /// thrown, so one failure names them all.
        public func fetch(
            _ roster: Census.Reader.Roster,
            fanout: Async.Fanout,
            progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
        ) async throws(Census.Reader.Error) -> [Census.Fetched] {
            let owners = Swift.Set(roster.repositories.map(\.owner.underlying)).sorted()
            for owner in owners { try Census.Reader.create("\(directory.string)/\(owner)") }
            let total = roster.repositories.count
            let outcomes = await fanout.map(roster.repositories) { repository -> (fetched: Census.Fetched?, reason: Swift.String) in
                do throws(Git.Client.Error) {
                    return (try Self.fetch(repository, into: self), "")
                } catch {
                    return (nil, "\(repository): \(Self.reason(error))")
                }
            } completed: { done in
                if done % 50 == 0 || done == total { progress("fetched \(done)/\(total) repositories") }
            }
            let failed = outcomes.filter { $0.fetched == nil }.map(\.reason)
            guard failed.isEmpty else { throw .unfetched(failed) }
            return outcomes.compactMap(\.fetched)
        }

        /// The clones in the cache that `roster` does not name, as paths under the directory: what a read of the cache
        /// excludes, so that a run holds the roster and nothing an earlier roster left behind.
        public func strays(beyond roster: Census.Reader.Roster) -> [Swift.String] {
            let named = Swift.Set(roster.repositories.map(\.description))
            return Census.Reader.Discovery(root: directory.string, excluding: []).repositories.filter { !named.contains($0) }
        }

        /// Where the clone of `repository` lies.
        func clone(of repository: GitHub.Repository.Slug) -> Swift.String {
            "\(directory.string)/\(repository)"
        }

        /// This blocks: it runs `git`.
        static func fetch(_ repository: GitHub.Repository.Slug, into cache: Self) throws(Git.Client.Error) -> Census.Fetched {
            let git = Git.Client()
            let text = cache.clone(of: repository)
            guard let directory = Census.Reader.Discovery.path(text) else { throw .object(text) }
            guard Census.Reader.Discovery.isDirectory(text + "/.git") else {
                try git.clone("\(cache.remote)\(repository).git", depth: 1 as Cardinal, to: directory)
                return .init(repository: repository, head: try git.head(at: directory), change: .cloned)
            }
            let before = try git.head(at: directory)
            let branch = try git.branch(at: directory)
            let reference: Git.Ref.Name
            do throws(Git.Ref.Name.Error) {
                reference = try Git.Ref.Name("refs/heads/\(branch)")
            } catch {
                throw .object("\(text) is on no branch")
            }
            try git.fetch("origin", ref: reference, at: directory)
            try git.merge("FETCH_HEAD", mode: .fast, at: directory)
            let head = try git.head(at: directory)
            return .init(repository: repository, head: head, change: head == before ? .unchanged : .forwarded)
        }

        /// Why `git` failed, in one line: the last line it wrote to standard error.
        static func reason(_ error: Git.Client.Error) -> Swift.String {
            guard case .command(let arguments, let termination, _, let stderr) = error else { return "\(error)" }
            let lines = Swift.String(decoding: stderr, as: Swift.UTF8.self).split(separator: "\n")
            let last = lines.last.map { $0.trimmingCharacters() } ?? ""
            return "git \(arguments.first ?? "") failed (\(termination)): \(last)"
        }
    }
#endif
