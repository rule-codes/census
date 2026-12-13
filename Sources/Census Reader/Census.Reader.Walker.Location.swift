#if Reader
    internal import Census
    internal import Package
    internal import Path
    internal import Tagged

    extension Census.Reader.Walker {
        struct Location: Sendable {
            var package: Census.Package.ID
            var target: Package::Package.Target.Name
            var file: Path
        }
    }
#endif
