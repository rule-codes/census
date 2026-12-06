#if Store && Rules
    public import Census
    public import Git
    public import GitHub
    public import Package
    import Package_Manager_Model
    import Path
    public import Tagged
    import Text
    import Version
    import Time

    extension Census.Revision.Facts {
        /// An invented organization's own `.github` repository at `commit`: it states `layer` for the organization's
        /// repositories that state none, or states none, and holds no package.
        public static func governing(
            _ organization: GitHub.Owner.Login,
            layer: Census.Layer?,
            commit: Git.Object.ID = .invented(1)
        ) -> Self {
            let slug = GitHub.Repository.Slug(owner: organization, name: ".github")
            return .init(
                revision: .init(repository: .init(id: .init(slug.description), origin: slug, organization: organization), commit: commit),
                metadata: .init(layer: layer)
            )
        }

        /// An invented repository `<organization>/<name>` at `commit`, stating `layer` and `class` when one is given, with one row of
        /// every kind of fact, holding one package with a library named for each of
        /// `products`, a regular target for each of `targets`, a test target, a dependency on each of `dependencies`
        /// (as `owner/name`), and a public struct at each of `types` in its first target.
        public static func invented(
            organization: GitHub.Owner.Login,
            name: GitHub.Repository.Name,
            commit: Git.Object.ID = .invented(1),
            layer: Census.Layer? = nil,
            class: Census.Repository.Class? = nil,
            dependencies: [GitHub.Repository.Slug] = [],
            products: [Package::Package.Product.Name],
            targets: [Package::Package.Target.Name],
            types: [Census.Declaration.Path]
        ) -> Self {
            let slug = GitHub.Repository.Slug(owner: organization, name: name)
            var facts = Self(
                revision: .init(
                    repository: .init(id: .init(slug.description), origin: slug, organization: organization),
                    commit: commit
                ),
                metadata: .init(layer: layer, class: `class`)
            )
            facts.hold(
                .init(id: .init(slug.description), name: .init(name.underlying), tools: .init(major: 6, minor: 4, patch: 0)),
                dependencies: dependencies,
                products: products,
                targets: targets,
                types: types
            )
            return facts
        }

        /// Adds an invented package to the repository, with one row of every kind of fact: a library named for each of
        /// `products`, a regular target for each of `targets`, a test target, a dependency on each of `dependencies`, and
        /// a public struct at each of `types` in its first target. A nested package is held at its own path.
        public mutating func hold(
            _ held: Census.Package,
            dependencies: [GitHub.Repository.Slug] = [],
            products: [Package::Package.Product.Name],
            targets: [Package::Package.Target.Name],
            types: [Census.Declaration.Path]
        ) {
            let package = held.id
            let first = targets.first ?? .init(held.name.underlying)
            packages.append(held)
            self.dependencies += dependencies.map {
                .init(package: package, identity: .init($0.name.underlying), location: "https://github.com/\($0).git")
            }
            self.products += products.map { .init(package: package, name: $0, targets: [.init($0.underlying)]) }
            self.targets +=
                targets.map { .init(package: package, name: $0, path: .invented("Sources/\($0)")) }
                + [.init(package: package, name: "\(first) Tests", kind: .test, path: .invented("Tests/\(first) Tests"))]
            declarations += types.map {
                .init(package: package, target: first, path: $0, file: .invented("Sources/\(first)/\($0).swift"))
            }
            traits.append(.init(package: package, name: "Invented"))
            requirements += dependencies.map {
                .init(package: package, target: first, name: $0.name.underlying, provider: .init($0.name.underlying))
            }
            imports += dependencies.map { .init(package: package, target: first, module: $0.name.underlying) }
            extensions += types.map {
                .init(package: package, target: first, extended: $0, file: .invented("Sources/\(first)/\($0).swift"))
            }
            members += types.map {
                .init(package: package, target: first, owner: $0, name: "init()", file: .invented("Sources/\(first)/\($0).swift"))
            }
            uses.append(.init(package: package, target: first, name: "init"))
            references += types.map { .init(package: package, target: first, written: .init(chain: $0)) }
        }

        /// Puts each target dependency on a product of `provider` behind a trait named for it: the edge it makes is gated.
        public mutating func gate(_ provider: Package::Package.Name) {
            requirements = requirements.map { dependency in
                guard dependency.provider == provider else { return dependency }
                return .init(
                    package: dependency.package,
                    target: dependency.target,
                    kind: dependency.kind,
                    name: dependency.name,
                    provider: dependency.provider,
                    platforms: dependency.platforms,
                    traits: [provider.underlying]
                )
            }
        }
    }

    extension Census.Revision.Facts {
        /// An invented library `rule-codes/<name>` with `targets`, a library for each of `products` (by default one for
        /// each target), and each target in `gated` wholly behind the traits it names, which the package declares.
        static func library(
            _ name: GitHub.Repository.Name,
            targets: [Package::Package.Target.Name],
            products: [Package::Package.Product.Name]? = nil,
            gated: [Package::Package.Target.Name: [String]]
        ) -> Self {
            var facts = Self.invented(
                organization: "rule-codes",
                name: name,
                products: products ?? targets.map { .init($0.underlying) },
                targets: targets,
                types: []
            )
            let package = facts.packages[0].id
            facts.targets = facts.targets.map { target in
                guard let traits = gated[target.name] else { return target }
                return .init(package: target.package, name: target.name, kind: target.kind, path: target.path, gates: traits, reads: traits)
            }
            facts.traits += Set(gated.values.flatMap { $0 }).sorted().map { .init(package: package, name: $0) }
            return facts
        }

        /// An invented package `rule-codes/<name>` whose first target takes `product` of `provider`, asking it for
        /// `traits`, and that depends on each repository of `above` in rule-codes as well.
        static func consumer(
            _ name: GitHub.Repository.Name,
            takes product: String,
            of provider: Self,
            asking traits: [String],
            above: [GitHub.Repository.Name] = []
        ) -> Self {
            var facts = Self.invented(
                organization: "rule-codes",
                name: name,
                dependencies: above.map { .init(owner: "rule-codes", name: $0) },
                products: [.init(name.underlying)],
                targets: [.init(name.underlying)],
                types: []
            )
            let package = facts.packages[0].id
            let identity = provider.packages[0].name.underlying
            facts.dependencies.append(
                .init(package: package, identity: .init(identity), location: "https://github.com/rule-codes/\(identity).git", traits: traits)
            )
            facts.requirements.append(.init(package: package, target: .init(name.underlying), name: product, provider: .init(identity)))
            return facts
        }
    }
#endif
