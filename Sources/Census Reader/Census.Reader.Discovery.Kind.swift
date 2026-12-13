#if Reader
    internal import Census

    extension Census.Reader.Discovery {
        enum Kind { case file, directory, other }
    }
#endif
