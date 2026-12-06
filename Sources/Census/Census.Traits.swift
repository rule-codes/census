public import Package
public import Tagged

extension Census {
    /// What the trait rules read of one run: each manifest's dependencies with the root package each comes from, the
    /// products its targets take, and each package's traits, products, targets and re-exports.
    public struct Traits: Hashable, Sendable {
        /// Each dependency with the root package of the run it comes from, or none when the run holds no such
        /// package.
        public let dependencies: [Located]
        public let requirements: [Census.Requirement]
        public let targets: [Census.Target]
        public let products: [Census.Product]
        public let traits: [Census.Trait]
        /// The imports that re-export a module, `@_exported`.
        public let exports: [Census.Import]

        public init(
            dependencies: [Located],
            requirements: [Census.Requirement],
            targets: [Census.Target],
            products: [Census.Product],
            traits: [Census.Trait],
            exports: [Census.Import]
        ) {
            self.dependencies = dependencies
            self.requirements = requirements
            self.targets = targets
            self.products = products
            self.traits = traits
            self.exports = exports
        }
    }
}

extension Census.Traits {
    /// A dependency with the root package it comes from.
    public struct Located: Hashable, Sendable {
        public let dependency: Census.Dependency
        public let from: Census.Package.ID?

        public init(_ dependency: Census.Dependency, from: Census.Package.ID?) {
            self.dependency = dependency
            self.from = from
        }
    }
}

extension Census.Traits {
    /// What one manifest asks of one dependency, and what it has to.
    public struct Derived: Hashable, Sendable {
        public let package: Census.Package.ID
        public let dependency: Census.Dependency
        public let from: Census.Package.ID
        /// The traits it asks for, by name.
        public let named: [String]
        /// For each product it takes whose target is wholly behind traits, those traits: it has to name one of each.
        public let required: [Requirement]
        /// The traits it names that change nothing it takes and that no package below it asks of the same
        /// dependency.
        public let unneeded: [String]

        public init(
            package: Census.Package.ID,
            dependency: Census.Dependency,
            from: Census.Package.ID,
            named: [String],
            required: [Requirement],
            unneeded: [String]
        ) {
            self.package = package
            self.dependency = dependency
            self.from = from
            self.named = named
            self.required = required
            self.unneeded = unneeded
        }
    }

    /// A product a manifest takes, its target that is wholly behind traits, and those traits.
    public struct Requirement: Hashable, Sendable {
        public let product: String
        public let target: Package::Package.Target.Name
        public let traits: [String]
        /// Whether the manifest asks for one of them, directly or through a trait that enables it.
        public let isNamed: Bool

        public init(product: String, target: Package::Package.Target.Name, traits: [String], isNamed: Bool) {
            self.product = product
            self.target = target
            self.traits = traits
            self.isNamed = isNamed
        }
    }
}

extension Census.Traits {
    /// What each manifest asks of each dependency that a package of the run is, in the order of the dependencies.
    public var derived: [Derived] {
        var traitsOf: [Census.Package.ID: [String: Census.Trait]] = [:]
        for trait in traits { traitsOf[trait.package, default: [:]][trait.name] = trait }
        var targetsOf: [Census.Package.ID: [Package::Package.Target.Name: Census.Target]] = [:]
        for target in targets { targetsOf[target.package, default: [:]][target.name] = target }
        var productsOf: [Census.Package.ID: [String: Census.Product]] = [:]
        for product in products { productsOf[product.package, default: [:]][product.name.underlying] = product }
        var takesOf: [Census.Package.ID: [Census.Requirement]] = [:]
        var targetEdges: [Census.Package.ID: [Package::Package.Target.Name: [Census.Requirement]]] = [:]
        var conditionsOf: [Census.Package.ID: [Package::Package.Target.Name: Set<String>]] = [:]
        for requirement in requirements {
            conditionsOf[requirement.package, default: [:]][requirement.target, default: []].formUnion(requirement.traits)
            switch requirement.kind {
            case .product: takesOf[requirement.package, default: []].append(requirement)
            case .target: targetEdges[requirement.package, default: [:]][requirement.target, default: []].append(requirement)
            }
        }
        var exportsOf: [Census.Package.ID: [Package::Package.Target.Name: [String]]] = [:]
        for export in exports where export.isExported {
            exportsOf[export.package, default: [:]][export.target, default: []].append(export.module)
        }
        var forwarding: [Census.Package.ID: Set<String>] = [:]
        var dependenciesOf: [Census.Package.ID: [Located]] = [:]
        for located in dependencies {
            forwarding[located.dependency.package, default: []].formUnion(located.dependency.conditions)
            dependenciesOf[located.dependency.package, default: []].append(located)
        }

        /// What the packages `package` depends on, at any depth, ask of `from`: one build turns all of it on (R7).
        func asked(of from: Census.Package.ID, below package: Census.Package.ID) -> Set<String> {
            var asked: Set<String> = []
            var seen: Set<Census.Package.ID> = [package]
            var pending = (dependenciesOf[package] ?? []).compactMap(\.from)
            while let next = pending.popLast() {
                guard seen.insert(next).inserted else { continue }
                for located in dependenciesOf[next] ?? [] {
                    if located.from == from { asked.formUnion(located.dependency.traits) }
                    if let further = located.from { pending.append(further) }
                }
            }
            return asked
        }

        /// The traits `named` turn on in `package`: those named and every trait they enable, `default` included.
        func enabled(_ named: [String], in package: Census.Package.ID) -> Set<String> {
            var on: Set<String> = []
            var pending = named
            while let next = pending.popLast() {
                guard on.insert(next).inserted else { continue }
                pending += traitsOf[package]?[next]?.enables ?? []
            }
            return on
        }

        /// The targets of `package` that taking `product` builds: its own, the targets they depend on, and the
        /// targets of the package they re-export, each once.
        func closure(of product: Census.Product, in package: Census.Package.ID) -> [Census.Target] {
            let own = targetsOf[package] ?? [:]
            var modules: [String: Package::Package.Target.Name] = [:]
            for name in own.keys { modules[Self.module(name.underlying)] = name }
            var seen: Set<Package::Package.Target.Name> = []
            var pending = product.targets
            var reached: [Census.Target] = []
            while let next = pending.popLast() {
                guard seen.insert(next).inserted, let target = own[next] else { continue }
                reached.append(target)
                pending += (targetEdges[package]?[next] ?? []).map { .init($0.name) }
                pending += (exportsOf[package]?[next] ?? []).compactMap { modules[$0] }
            }
            return reached
        }

        var derived: [Derived] = []
        for located in dependencies {
            guard let from = located.from else { continue }
            let dependency = located.dependency
            let consumer = dependency.package
            let taken = (takesOf[consumer] ?? []).filter { requirement in
                guard let provider = requirement.provider else {
                    return productsOf[from]?[requirement.name] != nil
                }
                return provider.underlying.lowercased() == dependency.identity.underlying
            }
            let on = enabled(dependency.traits, in: from)
            var required: [Requirement] = []
            var reached: Set<String> = []
            var judged: Set<String> = []
            for requirement in taken where judged.insert(requirement.name).inserted {
                guard let product = productsOf[from]?[requirement.name] else { continue }
                for target in product.targets {
                    guard let gates = targetsOf[from]?[target]?.gates, !gates.isEmpty else { continue }
                    required.append(.init(product: product.name.underlying, target: target, traits: gates, isNamed: !on.isDisjoint(with: gates)))
                }
                for target in closure(of: product, in: from) {
                    reached.formUnion(target.gates)
                    reached.formUnion(target.reads)
                    reached.formUnion(conditionsOf[from]?[target.name] ?? [])
                }
            }
            var unneeded: [String] = []
            if !taken.isEmpty {
                let declared = traitsOf[from] ?? [:]
                let below = enabled(Array(asked(of: from, below: consumer)), in: from)
                for name in dependency.traits where name != "default" {
                    guard let trait = declared[name], trait.enables.isEmpty, !reached.contains(name),
                        !(forwarding[from] ?? []).contains(name), !below.contains(name)
                    else { continue }
                    unneeded.append(name)
                }
            }
            derived.append(
                .init(package: consumer, dependency: dependency, from: from, named: dependency.traits, required: required, unneeded: unneeded)
            )
        }
        return derived
    }

    /// What the two trait rules find: a product's target behind traits the manifest asks for none of, and a trait it
    /// asks for that changes nothing it takes.
    public func findings(of rule: Census.Rule) -> [Census.Finding] {
        switch rule {
        case .unnamedTrait:
            Array(
                Set(
                    derived.flatMap { derived in
                        derived.required.filter { !$0.isNamed }.map { requirement in
                            Census.Finding(
                                rule: .unnamedTrait,
                                package: derived.package,
                                detail: "\(derived.dependency.identity.underlying): \(requirement.traits.joined(separator: " or ")) "
                                    + "for \(requirement.product)"
                            )
                        }
                    }
                )
            )

        case .unneededTrait:
            derived.flatMap { derived in
                derived.unneeded.map {
                    .init(rule: .unneededTrait, package: derived.package, detail: "\(derived.dependency.identity.underlying): \($0)")
                }
            }

        default: []
        }
    }

    /// The module a target builds, as an import names it: every character that is not a letter, a digit or `_`
    /// becomes `_`, and a leading digit gets one before it.
    static func module(_ target: String) -> String {
        var module = String(target.map { $0.isLetter || $0.isNumber || $0 == "_" ? $0 : "_" })
        if module.first?.isNumber == true { module = "_" + module }
        return module
    }
}
