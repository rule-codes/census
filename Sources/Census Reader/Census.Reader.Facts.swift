#if Reader
    internal import Census
    internal import Package_Graph_Syntax

    extension Census.Reader {
        struct Facts: Sendable {
            var lines: Swift.Int = 0
            var imports: [Census.Import] = []
            var declarations: [Census.Declaration] = []
            var extensions: [Census.Extension] = []
            var references: [Census.Reference] = []
            var members: [Census.Member] = []
            var locks: [Census.Lock] = []
            var uses: [Census.Member.Use] = []
            var gate: Package.Trait.Gate = .none
            var conditions: Swift.Set<Swift.String> = []
        }
    }
#endif
