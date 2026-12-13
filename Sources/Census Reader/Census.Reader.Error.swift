#if Reader
    public import Census

    extension Census.Reader {
        public enum Error: Swift.Error, Swift.Hashable, Swift.Sendable {
            case filesystem(Swift.String)
            case unborn(Swift.String)
            case unversioned(Swift.String)
            case roster(Swift.String)
            case unfetched([Swift.String])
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
            }
        }
    }
#endif
