#if Reader
    public import Census

    extension Census.Reader {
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
        }
    }

    extension Census.Reader.Summary {
        public var description: Swift.String { .init(summary: self) }
    }

    extension Swift.String {
        init(summary: Census.Reader.Summary) {
            self =
                "\(summary.repositories) repositories, \(summary.packages) packages, \(summary.targets) targets, "
                + "\(summary.files) files, \(summary.types) types, \(summary.members) members, \(summary.references) references "
                + "(aggregated rows: \(summary.resolved) resolved, \(summary.ambiguous) of them ambiguous, "
                + "\(summary.unresolved) unresolved), \(summary.failures) failures"
        }
    }
#endif
