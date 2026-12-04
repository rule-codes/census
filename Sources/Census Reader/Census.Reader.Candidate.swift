#if Reader
    public import Census

    extension Census.Reader {
        /// A declared type a written chain may name.
        public struct Candidate: Sendable, Hashable {
            public var path: Census.Declaration.Path
            /// The declaring target, an index into the caller's target list.
            public var target: Swift.Int
        }
    }
#endif
