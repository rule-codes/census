#if Refresh
    public import Census

    extension Census.Refresh {
        /// Why a refresh did not do what it was asked.
        public enum Failure: Swift.Error, Swift.Hashable, Swift.Sendable {
            /// The fleet's repositories could not be listed.
            case listing(Swift.String)
            /// The reader could not be started.
            case start(Swift.String)
            /// What was sent is no document of a reading.
            case document(Swift.String)
            /// The document is one, and is not taken: another reader's version, a repository outside the fleet, or one
            /// read with uncommitted changes.
            case refused(Swift.String)
            case database(Swift.String)
        }
    }
#endif
