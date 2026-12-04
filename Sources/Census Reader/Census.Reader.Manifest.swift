#if Reader
    internal import Census
    internal import Package_Manager

    extension Census.Reader {
        /// One package whose manifest evaluated: what SwiftPM says of it, and where its targets' sources are.
        struct Manifest: Sendable {
            /// The package's directory under the root; its identifier in the census.
            var path: Swift.String
            /// The directory of the repository that holds it.
            var repository: Swift.String
            var evaluation: Package.Manifest.Evaluation
            var sources: [Sources]
        }
    }
#endif
