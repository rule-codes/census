#if Reader
    public import Census

    extension Census.Reader {
        public enum Error: Swift.Error, Swift.Hashable, Swift.Sendable {
            /// The output directory or a table in it could not be written.
            case filesystem(Swift.String)
            /// The repository at this path under the root has no commit to read it at: it is no revision.
            case unborn(Swift.String)
            /// The package at this path under the root lies in no repository, so no revision holds its facts.
            case unversioned(Swift.String)
            /// This is no `owner/name`, so it names no repository of a roster.
            case roster(Swift.String)
            /// These repositories could not be brought to their remote's head, each with why.
            case unfetched([Swift.String])
            /// A metadata file does not say what is asked of it, with why.
            case metadata(Swift.String)
        }
    }

    extension Census.Reader.Error: Swift.CustomStringConvertible {
        public var description: Swift.String {
            switch self {
            case .filesystem(let message): message
            case .unborn(let path): "\(path) is a repository without a commit"
            case .unversioned(let path): "\(path) is a package in no repository"
            case .roster(let name): "\(name) is no owner/name"
            case .unfetched(let reasons): "could not fetch: " + reasons.joined(separator: "; ")
            case .metadata(let reason): reason
            }
        }
    }
#endif
