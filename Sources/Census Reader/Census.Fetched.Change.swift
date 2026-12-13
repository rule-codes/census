#if Reader
    public import Census

    extension Census.Fetched {
        public enum Change: Swift.String, Swift.Hashable, Swift.Sendable {
            case cloned
            case forwarded
            case unchanged
        }
    }
#endif
