#if Reader
    internal import Census
    internal import Package_Manager

    extension Census.Reader {
        /// One target of a package as its manifest declares it, with the Swift files under its directory.
        struct Sources: Sendable {
            /// The index of its package among the manifests.
            var package: Swift.Int
            var manifest: Package.Manifest.Target
            /// The source directory relative to the package, empty when none exists.
            var path: Swift.String
            var files: [Swift.String]
        }
    }

    extension Census.Reader.Sources {
        var name: Swift.String { manifest.name.underlying }
    }
#endif
