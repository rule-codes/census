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
        public struct Cache: Swift.Hashable, Swift.Sendable {
            public var directory: File.Path
            public var remote: Swift.String

            public init(directory: File.Path, remote: Swift.String = "https://github.com/") {
                self.directory = directory
                self.remote = remote
            }
        }
    }

    extension Census.Reader.Cache {
        public func fetch(
            _ roster: Census.Reader.Roster,
            fanout: Async.Fanout,
            progress: @escaping @Sendable (Swift.String) -> Void = { _ in }
        ) async throws(Census.Reader.Error) -> [Census.Fetched] {
            try await Self.fetch(self, roster, fanout: fanout, progress: progress)
        }

        public func strays(beyond roster: Census.Reader.Roster) -> [Swift.String] {
            Self.strays(self, beyond: roster)
        }

        func clone(of repository: GitHub.Repository.Slug) -> Swift.String {
            Self.clone(self, of: repository)
        }

        static func fetch(
            _ cache: Self,
            _ roster: Census.Reader.Roster,
            fanout: Async.Fanout,
            progress: @escaping @Sendable (Swift.String) -> Void
        ) async throws(Census.Reader.Error) -> [Census.Fetched] {
            let owners = Swift.Set(roster.repositories.map(\.owner.underlying)).sorted()
            for owner in owners { try Census.Reader.create("\(cache.directory.string)/\(owner)") }
            let total = roster.repositories.count
            let outcomes = await fanout.map(roster.repositories) { repository -> (fetched: Census.Fetched?, reason: Swift.String) in
                do throws(Git.Client.Error) {
                    return (try Self.fetch(repository, into: cache), "")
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

        static func strays(_ cache: Self, beyond roster: Census.Reader.Roster) -> [Swift.String] {
            let named = Swift.Set(roster.repositories.map(\.description))
            return Census.Reader.Discovery(root: cache.directory.string, excluding: []).repositories.filter { !named.contains($0) }
        }

        static func clone(_ cache: Self, of repository: GitHub.Repository.Slug) -> Swift.String {
            "\(cache.directory.string)/\(repository)"
        }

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

        static func reason(_ error: Git.Client.Error) -> Swift.String {
            guard case .command(let arguments, let termination, _, let stderr) = error else { return "\(error)" }
            let lines = Swift.String(decoding: stderr, as: Swift.UTF8.self).split(separator: "\n")
            let last = lines.last.map { $0.trimmingCharacters() } ?? ""
            return "git \(arguments.first ?? "") failed (\(termination)): \(last)"
        }
    }
#endif
