#if Reader
    internal import Census
    internal import Package
    internal import Path
    internal import Tagged

    extension Census.Reader.Walker {
        /// Where a source file sits: every fact read from it names its package, its target and the file.
        struct Location: Sendable {
            var package: Census.Package.ID
            var target: Package::Package.Target.Name
            /// The file, relative to its package.
            var file: Path
        }
    }
#endif
