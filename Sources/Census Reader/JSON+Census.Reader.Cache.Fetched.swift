public import Census
internal import GitHub_Standard
internal import Git_Standard
public import JSON

extension JSON {
    /// A fetched repository as one flat object: `repository`, `head`, `change`.
    public init(_ fetched: Census.Reader.Cache.Fetched) {
        self = .object([
            ("repository", .string(fetched.repository.description)),
            ("head", .string(fetched.head.rawValue)),
            ("change", .string(fetched.change.rawValue)),
        ])
    }
}
