#if Reader
    internal import Census
    internal import Package_Manager

    extension Census.Reader {
        struct Sources: Sendable {
            var package: Swift.Int
            var manifest: Package.Manifest.Target
            var path: Swift.String
            var files: [Swift.String]
        }
    }

    extension Census.Reader.Sources {
        var name: Swift.String { .init(name: self) }
    }

    extension Swift.String {
        init(name sources: Census.Reader.Sources) {
            self = sources.manifest.name.underlying
        }
    }
#endif
