#if Reader
    public import Census

    extension Census.Reader {
        /// What a written chain resolved to.
        public struct Resolution: Sendable, Hashable {
            /// One candidate per declaring target; empty when unresolved.
            public var candidates: [Candidate]
        }
    }

    extension Census.Reader.Resolution {
        public var ambiguous: Swift.Bool { Swift.Set(candidates.map(\.target)).count > 1 }
    }
#endif
