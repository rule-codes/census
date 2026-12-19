#if Reader
    internal import Census

    extension Census.Reader.Assembly.Resolution {
        struct Link: Hashable {
            var target: Swift.Int
            var from: Census.Declaration.Path
            var member: Swift.String
            var position: Census.Reference.Position
            var type: Census.Declaration.Path
            var declaring: Swift.Int
            var ambiguous: Swift.Bool
        }
    }
#endif
