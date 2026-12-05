#if Store && Rules
    public import Census
    public import Git
    public import GitHub
    public import Package
    public import Tagged

    extension Census.Laws {
        /// How an invented fleet is hosted and named. A fleet says the same in each form, so what the rules find in one
        /// they find in the others, of the same packages under other names.
        public enum Form: String, CaseIterable, Hashable, Sendable {
            /// An organization per layer, `swift-atoms`, `swift-molecules`, `swift-standards` and `swift-compositions`,
            /// each stating its layer in its own `.github` repository; a repository states none, and its name starts
            /// with `swift-`.
            case organizations
            /// One organization, `rule-codes`, whose `.github` repository states no layer; each repository states its
            /// own, and its name has no prefix.
            case one
            /// A fleet read while it moves: the atoms and the molecules are in the one organization already, and the
            /// standards and the compositions are where they were.
            case both
        }
    }

    extension Census.Laws.Form {
        /// Whether the libraries of `layer` are in the one organization.
        public func isMoved(_ layer: Census.Layer) -> Bool {
            switch self {
            case .organizations: false
            case .one: true
            case .both: layer == .atoms || layer == .molecules
            }
        }

        /// The organization that holds the libraries of `layer`.
        public func organization(of layer: Census.Layer) -> GitHub.Owner.Login {
            isMoved(layer) ? "rule-codes" : .init("swift-\(layer.rawValue)")
        }

        /// The name of the repository that holds the library of `layer` with the words `words`, written in lower case
        /// with hyphens: `alpha-beta` is `swift-alpha-beta`, or `alpha-beta`.
        public func name(_ layer: Census.Layer, _ words: String) -> GitHub.Repository.Name {
            isMoved(layer) ? .init(words) : .init("swift-\(words)")
        }

        /// The repository of the library `words` of `layer`.
        public func slug(_ layer: Census.Layer, _ words: String) -> GitHub.Repository.Slug {
            .init(owner: organization(of: layer), name: name(layer, words))
        }

        /// The path of the root package of the library `words` of `layer`, which is its repository's.
        public func package(_ layer: Census.Layer, _ words: String) -> Census.Package.ID {
            .init(slug(layer, words).description)
        }

        /// The identity a dependency on the library `words` of `layer` has: its repository's name.
        public func identity(_ layer: Census.Layer, _ words: String) -> String { name(layer, words).underlying }

        /// The layer a library of `layer` states itself: none where its organization states it.
        public func stated(_ layer: Census.Layer) -> Census.Layer? {
            isMoved(layer) ? layer : nil
        }

        /// The `.github` repositories of the form at `commit`: one per organization that holds a layer of `layers`,
        /// stating it, and the one organization's, stating none, when a layer of `layers` is in it.
        public func governing(
            _ layers: [Census.Layer] = [.atoms, .molecules, .compositions],
            at commit: Git.Object.ID
        ) -> [Census.Revision.Facts] {
            layers.filter { !isMoved($0) }.map { .governing(organization(of: $0), layer: $0, commit: commit) }
                + (layers.contains(where: isMoved) ? [.governing("rule-codes", layer: nil, commit: commit)] : [])
        }

        /// An invented library `words` of `layer` at `commit`, as ``Census/Revision/Facts/invented(organization:name:commit:layer:class:dependencies:products:targets:types:)``
        /// makes it.
        public func library(
            _ layer: Census.Layer,
            _ words: String,
            commit: Git.Object.ID = .invented(1),
            dependencies: [GitHub.Repository.Slug] = [],
            products: [Package::Package.Product.Name],
            targets: [Package::Package.Target.Name],
            types: [Census.Declaration.Path]
        ) -> Census.Revision.Facts {
            .invented(
                organization: organization(of: layer),
                name: name(layer, words),
                commit: commit,
                layer: stated(layer),
                dependencies: dependencies,
                products: products,
                targets: targets,
                types: types
            )
        }
    }
#endif
