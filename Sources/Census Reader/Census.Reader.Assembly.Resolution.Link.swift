#if Reader
    internal import Census

    extension Census.Reader.Assembly.Resolution {
        /// A reference and one type it resolves to, by the indices of the two targets.
        struct Link: Hashable {
            var target: Swift.Int
            var from: Census.Declaration.Path
            var position: Census.Reference.Position
            var type: Census.Declaration.Path
            var declaring: Swift.Int
            var ambiguous: Swift.Bool
        }
    }
#endif
