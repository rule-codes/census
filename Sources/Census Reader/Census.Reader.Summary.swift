#if Reader
    public import Census

    extension Census.Reader {
        /// What one run found, in counts.
        public struct Summary: Sendable {
            public var repositories = 0
            public var packages = 0
            public var targets = 0
            public var files = 0
            public var types = 0
            public var members = 0
            public var references = 0
            public var resolved = 0
            public var ambiguous = 0
            public var unresolved = 0
            public var failures = 0
            /// Repositories whose metadata file could not be read.
            public var unread = 0
        }
    }

    extension Census.Reader.Summary {
        public var description: Swift.String {
            "\(repositories) repositories, \(packages) packages, \(targets) targets, \(files) files, "
                + "\(types) types, \(members) members, \(references) references (aggregated rows: \(resolved) resolved, "
                + "\(ambiguous) of them ambiguous, \(unresolved) unresolved), \(failures) failures, "
                + "\(unread) repositories with metadata that could not be read"
        }
    }
#endif
