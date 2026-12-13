#if Reader
    internal import Census

    extension Census.Reader.Assembly.Resolution {
        struct Miss: Hashable {
            var target: Swift.Int
            var written: Census.Reference.Name
        }
    }
#endif
