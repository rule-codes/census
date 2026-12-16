#if Refresh
    public import Census

    extension Census.Refresh {
        public enum Failure: Swift.Error, Swift.Hashable, Swift.Sendable {
            case listing(Swift.String)
            case start(Swift.String)
            case document(Swift.String)
            case refused(Swift.String)
            case database(Swift.String)
            case issues(Swift.String)
        }
    }
#endif
