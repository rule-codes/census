#if Reader
    public import Census

    extension Census.Reader {
        public struct Resolution: Sendable, Hashable {
            public var candidates: [Candidate]
        }
    }

    extension Census.Reader.Resolution {
        public var ambiguous: Swift.Bool { Swift.Set(candidates.map(\.target)).count > 1 }
    }
#endif
