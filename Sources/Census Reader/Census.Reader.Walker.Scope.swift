#if Reader
    internal import Census

    extension Census.Reader.Walker {
        struct Scope {
            var kind: Kind
            var path: [Swift.String]
            var generics: [Swift.String]
            var moduleSelector: Swift.String
            var access: Census.Access?
            var requirements: Swift.String = ""
        }
    }
#endif
