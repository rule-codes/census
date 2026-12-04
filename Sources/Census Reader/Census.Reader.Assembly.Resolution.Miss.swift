#if Reader
    internal import Census

    extension Census.Reader.Assembly.Resolution {
        /// A name that resolved to no type, by the index of the target that writes it.
        struct Miss: Hashable {
            var target: Swift.Int
            var written: Census.Reference.Name
        }
    }
#endif
