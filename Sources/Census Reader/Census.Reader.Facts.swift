#if Reader
    internal import Census

    extension Census.Reader {
        /// What one Swift source file declares, imports and names, as the census's own values. A reference and an
        /// import are one per place they are written; the assembly counts them per target.
        struct Facts: Sendable {
            var lines: Swift.Int = 0
            var imports: [Census.Import] = []
            var declarations: [Census.Declaration] = []
            var extensions: [Census.Extension] = []
            var references: [Census.Reference] = []
            var members: [Census.Member] = []
            /// How often each member name is used: `name` for an access, `name(a:_:)` for a call, labels as the call
            /// site writes them. In the order of the names.
            var uses: [Census.Member.Use] = []
            /// How the file's content is wrapped in conditional compilation.
            var gate: Census.Reader.Gate = .none
            /// The identifiers its `#if` conditions name.
            var conditions: Swift.Set<Swift.String> = []
        }
    }
#endif
