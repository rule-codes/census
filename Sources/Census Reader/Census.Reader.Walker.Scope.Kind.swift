#if Reader
    internal import Census

    extension Census.Reader.Walker.Scope {
        /// What opened a scope.
        enum Kind { case type, `extension`, generics }
    }
#endif
