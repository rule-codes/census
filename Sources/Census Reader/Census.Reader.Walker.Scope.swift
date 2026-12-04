#if Reader
    internal import Census

    extension Census.Reader.Walker {
        /// One enclosing scope: a type body, an extension body, or a
        /// declaration that only brings generic parameters into scope.
        struct Scope {
            var kind: Kind
            var path: [Swift.String]
            var generics: [Swift.String]
            var moduleSelector: Swift.String
            /// The access level it writes; none when it writes none.
            var access: Census.Access?
            /// The requirements of an extension's `where` clause as written; empty for any other scope.
            var requirements: Swift.String = ""
        }
    }
#endif
