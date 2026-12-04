#if Reader
    public import Census
    public import File_System
    public import GitHub

    extension Census.Reader {
        /// The repositories a run reads at their pushed heads, each once, in the order first named.
        public struct Roster: Swift.Hashable, Swift.Sendable {
            public let repositories: [GitHub.Repository.Slug]

            public init(_ repositories: [GitHub.Repository.Slug]) {
                var seen: Swift.Set<GitHub.Repository.Slug> = []
                self.repositories = repositories.filter { seen.insert($0).inserted }
            }
        }
    }

    extension Census.Reader.Roster {
        /// The roster `names` spell, each `owner/name`. A name that is no such pair is refused and said.
        public init(names: [Swift.String]) throws(Census.Reader.Error) {
            var repositories: [GitHub.Repository.Slug] = []
            for name in names {
                guard let repository = GitHub.Repository.Slug(name) else { throw .roster(name) }
                repositories.append(repository)
            }
            self.init(repositories)
        }

        /// The roster a text lists, one `owner/name` per line. An empty line, and a line that starts with `#`, names
        /// nothing.
        public init(lines text: Swift.String) throws(Census.Reader.Error) {
            try self.init(
                names: text.split(separator: "\n").map { $0.trimmingCharacters() }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
            )
        }

        /// The roster the file at `path` lists. This blocks on the file system.
        public init(file path: File.Path) throws(Census.Reader.Error) {
            guard let text = Census.Reader.Discovery.text(at: path.string) else {
                throw .filesystem("cannot read the roster \(path.string)")
            }
            try self.init(lines: text)
        }
    }

    extension Census.Reader.Roster {
        /// Both rosters' repositories, each once.
        public static func + (first: Self, second: Self) -> Self {
            .init(first.repositories + second.repositories)
        }
    }
#endif
