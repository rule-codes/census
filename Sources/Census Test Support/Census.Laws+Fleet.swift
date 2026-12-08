#if Store && Rules
    public import Census
    public import Git
    public import GitHub
    public import Package
    public import Tagged

    extension Census.Laws {
        /// The organization that holds every invented library of the laws.
        public static let organization: GitHub.Owner.Login = "rule-codes"

        /// The repository of the invented library `words`, written in lower case with hyphens.
        public static func slug(_ words: String) -> GitHub.Repository.Slug {
            .init(owner: organization, name: .init(words))
        }

        /// The path of the root package of the invented library `words`, which is its repository's.
        public static func package(_ words: String) -> Census.Package.ID {
            .init(slug(words).description)
        }

        /// The identity a dependency on the invented library `words` has: its repository's name.
        public static func identity(_ words: String) -> String { words }

        /// An invented library `words` of `class` at `commit`, as
        /// ``Census/Revision/Facts/invented(organization:name:commit:class:dependencies:products:targets:types:)`` makes it.
        public static func library(
            _ class: Census.Repository.Class,
            _ words: String,
            commit: Git.Object.ID = .invented(1),
            dependencies: [GitHub.Repository.Slug] = [],
            products: [Package::Package.Product.Name],
            targets: [Package::Package.Target.Name],
            types: [Census.Declaration.Path]
        ) -> Census.Revision.Facts {
            .invented(
                organization: organization,
                name: .init(words),
                commit: commit,
                class: `class`,
                dependencies: dependencies,
                products: products,
                targets: targets,
                types: types
            )
        }
    }
#endif
