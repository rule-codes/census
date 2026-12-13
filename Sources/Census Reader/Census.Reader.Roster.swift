#if Reader
    public import Census
    public import File_System
    public import GitHub

    extension Census.Reader {
        public struct Roster: Swift.Hashable, Swift.Sendable {
            public let repositories: [GitHub.Repository.Slug]

            public init(_ repositories: [GitHub.Repository.Slug]) {
                var seen: Swift.Set<GitHub.Repository.Slug> = []
                self.repositories = repositories.filter { seen.insert($0).inserted }
            }
        }
    }

    extension Census.Reader.Roster {
        public init(names: [Swift.String]) throws(Census.Reader.Error) {
            var repositories: [GitHub.Repository.Slug] = []
            for name in names {
                guard let repository = GitHub.Repository.Slug(name) else { throw .roster(name) }
                repositories.append(repository)
            }
            self.init(repositories)
        }

        public init(lines text: Swift.String) throws(Census.Reader.Error) {
            try self.init(
                names: text.split(separator: "\n").map { $0.trimmingCharacters() }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
            )
        }

        public init(file path: File.Path) throws(Census.Reader.Error) {
            guard let text = Census.Reader.Discovery.text(at: path.string) else {
                throw .filesystem("cannot read the roster \(path.string)")
            }
            try self.init(lines: text)
        }
    }

    extension Census.Reader.Roster {
        public static func + (first: Self, second: Self) -> Self {
            .init(first.repositories + second.repositories)
        }
    }
#endif
