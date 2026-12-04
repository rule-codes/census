#if Reader
    internal import Census

    extension Census.Reader.Discovery {
        /// What a directory entry is, as far as the walk cares.
        enum Kind { case file, directory, other }
    }
#endif
