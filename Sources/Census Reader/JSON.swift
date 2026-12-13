#if Reader
    public import Census
    internal import Git
    internal import GitHub
    public import JSON

    extension JSON {
        public init(_ fetched: Census.Fetched) {
            self = .object([
                ("repository", .string(fetched.repository.description)),
                ("head", .string(fetched.head.rawValue)),
                ("change", .string(fetched.change.rawValue)),
            ])
        }
    }
#endif
