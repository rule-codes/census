#if Reader
    internal import Census
    internal import Package_Manager

    extension Census.Reader {
        struct Manifest: Sendable {
            var path: Swift.String
            var repository: Swift.String
            var evaluation: Package.Manifest.Evaluation
            var sources: [Sources]
        }
    }
#endif
