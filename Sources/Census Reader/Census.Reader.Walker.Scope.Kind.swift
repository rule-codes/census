#if Reader
    internal import Census

    extension Census.Reader.Walker.Scope {
        enum Kind { case type, `extension`, generics }
    }
#endif
