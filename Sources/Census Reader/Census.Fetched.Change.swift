#if Reader
    public import Census

    extension Census.Fetched {
        /// What a fetch did to a clone.
        public enum Change: Swift.String, Swift.Hashable, Swift.Sendable {
            /// There was no clone: it was made.
            case cloned
            /// The remote's head had moved: the clone was fast-forwarded to it.
            case forwarded
            /// The clone was at the remote's head already.
            case unchanged
        }
    }
#endif
