#if Reader
    public import Census

    extension Census.Reader {
        public struct Candidate: Sendable, Hashable {
            public var path: Census.Declaration.Path
            public var target: Swift.Int
        }
    }
#endif
