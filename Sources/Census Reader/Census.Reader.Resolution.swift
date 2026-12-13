#if Reader
    public import Census

    extension Census.Reader {
        public struct Resolution: Sendable, Hashable {
            public var candidates: [Candidate]
        }
    }

    extension Census.Reader.Resolution {
        public var ambiguous: Swift.Bool { .init(ambiguous: self) }
    }

    extension Swift.Bool {
        init(ambiguous resolution: Census.Reader.Resolution) {
            self = Swift.Set(resolution.candidates.map(\.target)).count > 1
        }
    }
#endif
