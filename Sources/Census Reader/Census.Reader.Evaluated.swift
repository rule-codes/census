#if Reader
    internal import Census

    extension Census.Reader {
        /// One package's evaluation, or why it has none.
        enum Evaluated: Sendable {
            case manifest(Manifest)
            case failure(Swift.String)
        }
    }
#endif
