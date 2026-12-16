import Package
import Tagged

extension Census.Burden {
    struct Graph {
        let dependencies: [Census.Package.ID: [Census.Traits.Located]]
        let requirements: [Census.Package.ID: [Package::Package.Target.Name: [Census.Requirement]]]
        let targets: [Census.Package.ID: [Package::Package.Target.Name]]
        let products: [Census.Package.ID: [Swift.String: [Package::Package.Target.Name]]]
        let traits: [Census.Package.ID: [Swift.String: [Swift.String]]]

        init(_ traits: Census.Traits) {
            var dependencies: [Census.Package.ID: [Census.Traits.Located]] = [:]
            for located in traits.dependencies { dependencies[located.dependency.package, default: []].append(located) }
            var requirements: [Census.Package.ID: [Package::Package.Target.Name: [Census.Requirement]]] = [:]
            for requirement in traits.requirements {
                requirements[requirement.package, default: [:]][requirement.target, default: []].append(requirement)
            }
            var targets: [Census.Package.ID: [Package::Package.Target.Name]] = [:]
            for target in traits.targets { targets[target.package, default: []].append(target.name) }
            var products: [Census.Package.ID: [Swift.String: [Package::Package.Target.Name]]] = [:]
            for product in traits.products { products[product.package, default: [:]][product.name.underlying] = product.targets }
            var declared: [Census.Package.ID: [Swift.String: [Swift.String]]] = [:]
            for trait in traits.traits { declared[trait.package, default: [:]][trait.name] = trait.enables }
            self.dependencies = dependencies
            self.requirements = requirements
            self.targets = targets
            self.products = products
            self.traits = declared
        }
    }
}

extension Census.Burden.Graph {

    static func name(_ located: Census.Traits.Located) -> Swift.String {
        located.from?.underlying ?? located.dependency.identity.underlying
    }

    func expand(_ named: [Swift.String], in package: Census.Package.ID) -> Swift.Set<Swift.String> {
        var on: Swift.Set<Swift.String> = []
        var pending = named.isEmpty ? ["default"] : named
        while let next = pending.popLast() {
            guard on.insert(next).inserted else { continue }
            pending += traits[package]?[next] ?? []
        }
        return on
    }

    static func isOn(_ requirement: Census.Requirement, under enabled: Swift.Set<Swift.String>) -> Bool {
        requirement.traits.isEmpty || !enabled.isDisjoint(with: requirement.traits)
    }

    func provides(_ requirement: Census.Requirement, _ located: Census.Traits.Located) -> Bool {
        guard requirement.kind == .product else { return false }
        if let provider = requirement.provider,
            provider.underlying.lowercased() == located.dependency.identity.underlying.lowercased()
        {
            return true
        }
        guard let from = located.from else { return false }
        return products[from]?[requirement.name] != nil
    }

    func used(by package: Census.Package.ID, under enabled: Swift.Set<Swift.String>) -> [Census.Traits.Located] {
        let all = dependencies[package] ?? []
        var used: Swift.Set<Swift.Int> = []
        for requirements in (requirements[package] ?? [:]).values {
            for requirement in requirements where requirement.kind == .product && Self.isOn(requirement, under: enabled) {
                let matches = all.indices.filter { provides(requirement, all[$0]) }
                if matches.isEmpty, requirement.provider == nil { return all }
                used.formUnion(matches)
            }
        }
        return all.indices.filter(used.contains).map { all[$0] }
    }

    func resolution(of root: Census.Package.ID, dropping dropped: Swift.Set<Swift.String> = [], of library: Census.Package.ID? = nil) -> Resolution {
        var resolution = Resolution(enabled: [root: expand([], in: root)])
        var changed = true
        while changed {
            changed = false
            var seen: Swift.Set<Census.Package.ID> = []
            var pending = [root]
            while let package = pending.popLast() {
                guard seen.insert(package).inserted else { continue }
                for located in used(by: package, under: resolution.enabled[package] ?? []) {
                    let name = Self.name(located)
                    if package == library, dropped.contains(name) { continue }
                    if resolution.resolved.insert(name).inserted { changed = true }
                    guard let from = located.from, from != root else { continue }
                    let before = resolution.enabled[from]
                    let after = (before ?? []).union(expand(located.dependency.traits, in: from))
                    if before != after {
                        resolution.enabled[from] = after
                        changed = true
                    }
                    pending.append(from)
                }
            }
        }
        return resolution
    }

    func built(by root: Census.Package.ID, under resolution: Resolution) -> [Census.Package.ID: Swift.Set<Swift.String>] {
        var built: [Census.Package.ID: Swift.Set<Swift.String>] = [:]
        var reached: [Census.Package.ID: Swift.Set<Package::Package.Target.Name>] = [:]
        var pending = (targets[root] ?? []).map { (root, $0) }
        while let (package, target) = pending.popLast() {
            guard reached[package, default: []].insert(target).inserted else { continue }
            let enabled = resolution.enabled[package] ?? []
            for requirement in requirements[package]?[target] ?? [] where Self.isOn(requirement, under: enabled) {
                switch requirement.kind {
                case .target:
                    pending.append((package, .init(requirement.name)))

                case .product:
                    for located in dependencies[package] ?? [] where provides(requirement, located) {
                        built[package, default: []].insert(Self.name(located))
                        guard let from = located.from else { continue }
                        pending += (products[from]?[requirement.name] ?? []).map { (from, $0) }
                    }
                }
            }
        }
        return built
    }
}

extension Census.Burden.Graph {
    func burdens(of asked: Census.Package.ID?) -> [Census.Burden] {
        var usersOf: [Census.Package.ID: [Census.Package.ID]] = [:]
        for (package, located) in dependencies {
            for library in Swift.Set(located.compactMap(\.from)) where library != package {
                if let asked, library != asked { continue }
                usersOf[library, default: []].append(package)
            }
        }
        var resolutions: [Census.Package.ID: Resolution] = [:]
        var builds: [Census.Package.ID: Swift.Set<Swift.String>] = [:]
        func resolved(_ root: Census.Package.ID) -> (Resolution, Swift.Set<Swift.String>) {
            if let resolution = resolutions[root], let built = builds[root] { return (resolution, built) }
            let resolution = self.resolution(of: root)
            let built = self.built(by: root, under: resolution).values.reduce(into: Swift.Set<Swift.String>()) { $0.formUnion($1) }
            resolutions[root] = resolution
            builds[root] = built
            return (resolution, built)
        }
        return usersOf.keys.sorted { $0.underlying < $1.underlying }.map { library in
            let declared = dependencies[library] ?? []
            let users = (usersOf[library] ?? []).sorted { $0.underlying < $1.underlying }.map { user in
                let (resolution, built) = resolved(user)
                let enabled = resolution.enabled[library] ?? []
                let used = Swift.Set(self.used(by: library, under: enabled).map(Self.name))
                let unbuilt = used.subtracting(built)
                let without = unbuilt.isEmpty ? resolution : self.resolution(of: user, dropping: unbuilt, of: library)
                let gated = declared.filter { located in
                    let taking = (requirements[library] ?? [:]).values.joined().filter { provides($0, located) }
                    return !taking.isEmpty && taking.allSatisfy { !$0.traits.isEmpty }
                }
                let taken = (requirements[user] ?? [:]).values.joined().filter { requirement in
                    (dependencies[user] ?? []).contains { $0.from == library && provides(requirement, $0) }
                }
                return Census.Burden.User(
                    package: user,
                    products: Swift.Set(taken.map(\.name)).sorted(),
                    traits: enabled.sorted(),
                    built: Swift.Set(declared.map(Self.name)).intersection(built).sorted(),
                    unbuilt: unbuilt.sorted(),
                    resolved: resolution.resolved.subtracting(without.resolved).sorted(),
                    kept: Swift.Set(gated.map(Self.name)).subtracting(used).subtracting(resolution.resolved).sorted()
                )
            }
            return Census.Burden(package: library, dependencies: dependencies(of: library), users: users)
        }
    }

    func dependencies(of library: Census.Package.ID) -> [Census.Burden.Dependency] {
        let own = requirements[library] ?? [:]
        return (dependencies[library] ?? []).map { located in
            var targets: Swift.Set<Package::Package.Target.Name> = []
            var conditions: Swift.Set<Swift.String> = []
            var isOpen = false
            for (target, requirements) in own {
                for requirement in requirements where provides(requirement, located) {
                    targets.insert(target)
                    if requirement.traits.isEmpty { isOpen = true } else { conditions.formUnion(requirement.traits) }
                }
            }
            let products = (self.products[library] ?? [:]).filter { _, roots in
                var seen: Swift.Set<Package::Package.Target.Name> = []
                var pending = roots
                while let next = pending.popLast() {
                    guard seen.insert(next).inserted else { continue }
                    if targets.contains(next) { return true }
                    pending += (own[next] ?? []).filter { $0.kind == .target }.map { .init($0.name) }
                }
                return false
            }
            return Census.Burden.Dependency(
                name: Self.name(located),
                targets: targets.map(\.underlying).sorted(),
                products: products.keys.sorted(),
                traits: isOpen ? [] : conditions.sorted()
            )
        }
    }
}

extension Census.Burden.Graph {
    func untraited() -> [Census.Finding] {
        var usersOf: [Census.Package.ID: [Census.Package.ID]] = [:]
        for (package, located) in dependencies {
            for library in Swift.Set(located.compactMap(\.from)) where library != package {
                usersOf[library, default: []].append(package)
            }
        }
        var resolutions: [Census.Package.ID: (Resolution, Swift.Set<Swift.String>)] = [:]
        func resolved(_ root: Census.Package.ID) -> (Resolution, Swift.Set<Swift.String>) {
            if let held = resolutions[root] { return held }
            let resolution = self.resolution(of: root)
            let built = self.built(by: root, under: resolution).values.reduce(into: Swift.Set<Swift.String>()) { $0.formUnion($1) }
            resolutions[root] = (resolution, built)
            return (resolution, built)
        }
        var findings: [Census.Finding] = []
        for library in usersOf.keys.sorted(by: { $0.underlying < $1.underlying }) {
            let shipped = Swift.Set((products[library] ?? [:]).keys)
            for dependency in dependencies(of: library) where dependency.traits.isEmpty && !dependency.targets.isEmpty {
                guard !shipped.subtracting(dependency.products).isEmpty else { continue }
                var most: (user: Census.Package.ID, packages: Swift.Int)?
                for user in (usersOf[library] ?? []).sorted(by: { $0.underlying < $1.underlying }) where judged(user, of: library) {
                    let (resolution, built) = resolved(user)
                    let enabled = resolution.enabled[library] ?? []
                    let used = Swift.Set(self.used(by: library, under: enabled).map(Self.name))
                    guard used.contains(dependency.name), !built.contains(dependency.name) else { continue }
                    let without = self.resolution(of: user, dropping: [dependency.name], of: library)
                    let packages = resolution.resolved.subtracting(without.resolved).count
                    if packages > (most?.packages ?? 0) { most = (user, packages) }
                }
                guard let most else { continue }
                findings.append(
                    .init(
                        rule: .untraitedPartialDependency,
                        package: library,
                        detail: Self.detail(dependency, of: library, saving: most.packages, for: most.user, named: trait(for: dependency, of: library))
                    )
                )
            }
        }
        return findings
    }

    func judged(_ user: Census.Package.ID, of library: Census.Package.ID) -> Bool {
        let declared = products[library] ?? [:]
        let located = (dependencies[user] ?? []).filter { $0.from == library }
        return (requirements[user] ?? [:]).values.joined().allSatisfy { requirement in
            !located.contains { provides(requirement, $0) } || declared[requirement.name] != nil
        }
    }

    func trait(for dependency: Census.Burden.Dependency, of library: Census.Package.ID) -> Swift.String? {
        var shipped: Swift.Set<Swift.String> = []
        var pending = (products[library] ?? [:]).values.joined().map(\.underlying)
        while let next = pending.popLast() {
            guard shipped.insert(next).inserted else { continue }
            pending += (requirements[library]?[.init(next)] ?? []).filter { $0.kind == .target }.map(\.name)
        }
        let taking = dependency.targets.filter(shipped.contains)
        guard taking.count == 1, let gated = taking.first else { return nil }
        let concept = Package::Package.Concept(Census.Repository.ID(library.underlying))
        let primaries = (targets[library] ?? []).filter { Package::Package.Concept($0) == concept }
        for primary in primaries where gated.hasPrefix(primary.underlying + " ") {
            return Swift.String(gated.dropFirst(primary.underlying.count + 1)).replacing(" ", with: "_")
        }
        return nil
    }

    static func detail(
        _ dependency: Census.Burden.Dependency,
        of library: Census.Package.ID,
        saving packages: Swift.Int,
        for user: Census.Package.ID,
        named trait: Swift.String?
    ) -> Swift.String {
        let behind = trait.map { "a trait \($0)" } ?? "a trait"
        let counted = packages == 1 ? "1 package" : "\(packages) packages"
        return "\(dependency.name) for \(dependency.targets.joined(separator: ", ")): \(behind) keeps \(counted) from \(user.underlying)"
    }
}
