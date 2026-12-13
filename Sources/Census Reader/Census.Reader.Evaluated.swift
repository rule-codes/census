#if Reader
    internal import Census

    extension Census.Reader {
        enum Evaluated: Sendable {
            case manifest(Manifest)
            case failure(Swift.String)
        }
    }
#endif
