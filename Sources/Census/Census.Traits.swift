import Package
import Tagged

extension Census {
    public struct Traits: Hashable, Sendable {
        public let dependencies: [Located]
        public let requirements: [Census.Requirement]
        public let targets: [Census.Target]
        public let products: [Census.Product]
        public let traits: [Census.Trait]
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
    public var derived: [Derived] { .init(derived: self) }

    public var unstated: [Census.Finding] { .init(unstated: self) }

    public func findings(of rule: Census.Rule) -> [Census.Finding] { Self.findings(self, of: rule) }

    static func findings(_ traits: Self, of rule: Census.Rule) -> [Census.Finding] {
        switch rule {
        case .unnamedTrait:
            Array(
                Set(
                    traits.unstated
                        + traits.derived.flatMap { derived in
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
            traits.derived.flatMap { derived in
                derived.unneeded.map {
                    .init(rule: .unneededTrait, package: derived.package, detail: "\(derived.dependency.identity.underlying): \($0)")
                }
            }

        case .untraitedPartialDependency:
            Census.Burden.Graph(traits).untraited()

        case .unconditionedTraitDependency:
            [Census.Finding](unconditioned: traits)

        default: []
        }
    }

    static func module(_ target: String) -> String {
        var module = String(target.map { $0.isLetter || $0.isNumber || $0 == "_" ? $0 : "_" })
        if module.first?.isNumber == true { module = "_" + module }
        return module
    }
}

extension Array where Element == Census.Traits.Derived {
    init(derived traits: Census.Traits) {
        var traitsOf: [Census.Package.ID: [String: Census.Trait]] = [:]
        for trait in traits.traits { traitsOf[trait.package, default: [:]][trait.name] = trait }
        var targetsOf: [Census.Package.ID: [Package::Package.Target.Name: Census.Target]] = [:]
        for target in traits.targets { targetsOf[target.package, default: [:]][target.name] = target }
        var productsOf: [Census.Package.ID: [String: Census.Product]] = [:]
        for product in traits.products { productsOf[product.package, default: [:]][product.name.underlying] = product }
        var takesOf: [Census.Package.ID: [Census.Requirement]] = [:]
        var targetEdges: [Census.Package.ID: [Package::Package.Target.Name: [Census.Requirement]]] = [:]
        var conditionsOf: [Census.Package.ID: [Package::Package.Target.Name: Set<String>]] = [:]
        for requirement in traits.requirements {
            conditionsOf[requirement.package, default: [:]][requirement.target, default: []].formUnion(requirement.traits)
            switch requirement.kind {
            case .product: takesOf[requirement.package, default: []].append(requirement)
            case .target: targetEdges[requirement.package, default: [:]][requirement.target, default: []].append(requirement)
            }
        }
        var exportsOf: [Census.Package.ID: [Package::Package.Target.Name: [String]]] = [:]
        for export in traits.exports where export.isExported {
            exportsOf[export.package, default: [:]][export.target, default: []].append(export.module)
        }
        var forwarding: [Census.Package.ID: Set<String>] = [:]
        var dependenciesOf: [Census.Package.ID: [Census.Traits.Located]] = [:]
        for located in traits.dependencies {
            forwarding[located.dependency.package, default: []].formUnion(located.dependency.conditions)
            dependenciesOf[located.dependency.package, default: []].append(located)
        }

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

        func enabled(_ named: [String], in package: Census.Package.ID) -> Set<String> {
            var on: Set<String> = []
            var pending = named
            while let next = pending.popLast() {
                guard on.insert(next).inserted else { continue }
                pending += traitsOf[package]?[next]?.enables ?? []
            }
            return on
        }

        func closure(of product: Census.Product, in package: Census.Package.ID) -> [Census.Target] {
            let own = targetsOf[package] ?? [:]
            var modules: [String: Package::Package.Target.Name] = [:]
            for name in own.keys { modules[Census.Traits.module(name.underlying)] = name }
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

        var derived: [Census.Traits.Derived] = []
        for located in traits.dependencies {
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
            var required: [Census.Traits.Requirement] = []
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
                let below = enabled([String](asked(of: from, below: consumer)), in: from)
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
        self = derived
    }
}

extension Array where Element == Census.Finding {
    init(unstated traits: Census.Traits) {
        var enablesOf: [Census.Package.ID: [String: [String]]] = [:]
        for trait in traits.traits { enablesOf[trait.package, default: [:]][trait.name] = trait.enables }
        var below: [Census.Package.ID: [Census.Traits.Located]] = [:]
        for located in traits.dependencies { below[located.dependency.package, default: []].append(located) }
        var findings: Set<Census.Finding> = []
        for package in Set(traits.dependencies.filter(\.isBuilt).map(\.dependency.package)) {
            var named: [Census.Package.ID: Set<String>] = [:]
            var needed: Set<Census.Package.ID> = []
            for located in below[package] ?? [] {
                guard let library = located.from else { continue }
                if located.dependency.traits.contains(where: { $0 != "default" }) { needed.insert(library) }
                var pending = located.dependency.traits
                while let next = pending.popLast() {
                    guard named[library, default: []].insert(next).inserted else { continue }
                    pending += enablesOf[library]?[next] ?? []
                }
            }
            var asked: [Census.Package.ID: [String: Census.Package.ID]] = [:]
            var seen: Set<Census.Package.ID> = [package]
            var pending = (below[package] ?? []).compactMap { $0.from ?? $0.within }
            while let next = pending.popLast() {
                guard seen.insert(next).inserted else { continue }
                for located in below[next] ?? [] {
                    if let further = located.from ?? located.within { pending.append(further) }
                    guard let library = located.from else { continue }
                    for trait in located.dependency.traits where trait != "default" {
                        if let held = asked[library]?[trait], held.underlying <= next.underlying { continue }
                        asked[library, default: [:]][trait] = next
                    }
                }
            }
            for (library, traits) in asked where needed.contains(library) {
                for (trait, asker) in traits where !(named[library] ?? []).contains(trait) {
                    findings.insert(
                        .init(rule: .unnamedTrait, package: package, detail: "\(library.underlying): \(trait), which \(asker.underlying) asks")
                    )
                }
            }
        }
        self = [Census.Finding](findings)
    }
}
