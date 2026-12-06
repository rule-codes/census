#if Reader
    internal import Cardinal
    internal import Census
    internal import GitHub
    internal import Package
    internal import Package_Manager
    internal import Path
    internal import Tagged
    internal import Time

    extension Census.Reader {
        /// Turns what was read into a reading: each revision with the facts of its packages, and the run's references
        /// resolved across them.
        struct Assembly {
            var root: Swift.String
            /// The repositories, in the order of their paths, each with what its metadata states and no other fact yet.
            var revisions: [Census.Revision.Facts]
            var manifests: [Manifest]
            var sources: [Sources]
            /// `(index into sources, file relative to the target directory, facts)`.
            var files: [(Swift.Int, Swift.String, Facts?)]
            var failures: [(path: Swift.String, reason: Swift.String)]
        }
    }

    extension Census.Reader.Assembly {
        func reading(
            name: Swift.String,
            at: Time.Instant
        ) throws(Census.Reader.Error) -> (Census.Run.Reading, Census.Reader.Summary) {
            var summary = Census.Reader.Summary()
            summary.repositories = revisions.count
            summary.packages = manifests.count
            summary.targets = sources.count
            summary.files = files.count
            summary.failures = failures.count

            summary.unread = revisions.count { $0.metadata.unread != nil }
            var facts = revisions
            var repositories: [Swift.String: Swift.Int] = [:]
            for (offset, revision) in revisions.enumerated() { repositories[revision.revision.repository.id.underlying] = offset }
            var homes: [Swift.Int] = []
            for manifest in manifests {
                guard let home = repositories[manifest.repository] else { throw .unversioned(manifest.path) }
                homes.append(home)
            }
            /// The revision that holds the facts of the target at `index`.
            func home(_ index: Swift.Int) -> Swift.Int { homes[sources[index].package] }

            for (manifest, home) in zip(manifests, homes) {
                facts[home].packages.append(Self.package(manifest))
                facts[home].dependencies += Self.dependencies(manifest)
                facts[home].traits += Self.traits(manifest)
                facts[home].products += Self.products(manifest)
            }
            let graph = Graph(
                manifests: manifests,
                sources: sources,
                targetIndex: Self.targetIndex(manifests: manifests, sources: sources),
                dependencyPackages: dependencyPackages()
            )
            var counts = [(files: Swift.Int, lines: Swift.Int)](repeating: (0, 0), count: sources.count)
            var gates = [[Census.Reader.Gate]](repeating: [], count: sources.count)
            var conditions = [Swift.Set<Swift.String>](repeating: [], count: sources.count)
            for (target, _, read) in files {
                counts[target].files += 1
                counts[target].lines += read?.lines ?? 0
                // WHY: a file that could not be read may hold anything, so the target is not gated.
                gates[target].append(read?.gate ?? .open)
                conditions[target].formUnion(read?.conditions ?? [])
            }
            let declared = manifests.map { Swift.Set($0.evaluation.traits.map(\.name)) }
            for (index, target) in sources.enumerated() {
                facts[home(index)].targets.append(
                    .init(
                        package: package(index),
                        name: target.manifest.name,
                        kind: target.manifest.kind,
                        path: target.path.isEmpty ? nil : Census.Reader.file(target.path),
                        files: Cardinal(Swift.UInt(counts[index].files)),
                        lines: Cardinal(Swift.UInt(counts[index].lines)),
                        gates: Census.Reader.Gate.traits(of: gates[index], declared: declared[target.package]),
                        reads: conditions[index].union(target.manifest.settings.flatMap { $0.traits ?? [] })
                            .intersection(declared[target.package]).sorted()
                    )
                )
                facts[home(index)].requirements += dependencies(of: index, in: graph)
            }

            // WHY: imports, uses and references are counted per target; the rows of a target follow each other.
            var imports = [[Census.Import: Swift.Int]](repeating: [:], count: sources.count)
            var uses = [[Swift.String: Cardinal]](repeating: [:], count: sources.count)
            var references = [[Census.Reference: Swift.Int]](repeating: [:], count: sources.count)
            for (target, _, read) in files {
                guard let read else { continue }
                for imported in Swift.Set(read.imports) { imports[target][imported, default: 0] += 1 }
                for use in read.uses { uses[target][use.name, default: 0] += use.count }
                for reference in read.references { references[target][reference, default: 0] += 1 }
                facts[home(target)].extensions += read.extensions
            }
            for index in sources.indices {
                facts[home(index)].imports += imports[index].sorted { Self.precedes($0.key, $1.key) }.map { imported, count in
                    var imported = imported
                    imported.files = Cardinal(Swift.UInt(count))
                    return imported
                }
                facts[home(index)].uses += uses[index].sorted { $0.key < $1.key }.map { name, count in
                    .init(package: package(index), target: sources[index].manifest.name, name: name, count: count)
                }
            }

            // WHY: declarations and members come file by file in the order of package, target and file.
            let ordered = files.sorted { left, right in
                (manifests[sources[left.0].package].path, sources[left.0].name, left.1)
                    < (manifests[sources[right.0].package].path, sources[right.0].name, right.1)
            }
            var declarations: [(path: Census.Declaration.Path, target: Swift.Int)] = []
            for (target, _, read) in ordered {
                guard let read else { continue }
                declarations += read.declarations.map { ($0.path, target) }
                facts[home(target)].declarations += read.declarations
                facts[home(target)].members += read.members
                summary.types += read.declarations.count
                summary.members += read.members.count
            }

            var written: [(target: Swift.Int, reference: Census.Reference)] = []
            for index in sources.indices {
                for (reference, count) in references[index].sorted(by: { Self.precedes($0.key, $1.key) }) {
                    var reference = reference
                    reference.count = Cardinal(Swift.UInt(count))
                    summary.references += count
                    written.append((index, reference))
                    facts[home(index)].references.append(reference)
                }
            }
            let resolution = Resolution(assembly: self, graph: graph, declarations: declarations).links(of: written)
            summary.resolved = resolution.resolved.count
            summary.ambiguous = resolution.resolved.filter(\.isAmbiguous).count
            summary.unresolved = resolution.unresolved.count

            for failure in failures {
                let enclosing = Census.Reader.enclosing(failure.path, in: revisions.map(\.revision.repository.id.underlying))
                guard let home = repositories[enclosing] else { throw .unversioned(failure.path) }
                facts[home].failures.append(.init(package: .init(failure.path), reason: failure.reason))
            }
            return (
                .init(name: name, at: at, revisions: facts, resolved: resolution.resolved, unresolved: resolution.unresolved),
                summary
            )
        }

        /// The package of the target at `index`.
        func package(_ index: Swift.Int) -> Census.Package.ID {
            .init(manifests[sources[index].package].path)
        }
    }

    extension Census.Reader.Assembly {
        static func package(_ manifest: Census.Reader.Manifest) -> Census.Package {
            .init(
                id: .init(manifest.path),
                name: manifest.evaluation.name,
                isNested: manifest.path != manifest.repository,
                tools: manifest.evaluation.toolsVersion
            )
        }

        static func dependencies(_ manifest: Census.Reader.Manifest) -> [Census.Dependency] {
            manifest.evaluation.dependencies.map { dependency in
                .init(
                    package: .init(manifest.path),
                    identity: dependency.identity,
                    kind: Self.kind(dependency.source),
                    location: Self.location(dependency.source),
                    requirement: Self.requirement(dependency.requirement),
                    traits: dependency.traits.map(\.name),
                    conditions: Swift.Set(dependency.traits.flatMap { $0.condition?.traits ?? [] }).sorted()
                )
            }
        }

        static func traits(_ manifest: Census.Reader.Manifest) -> [Census.Trait] {
            manifest.evaluation.traits.map { .init(package: .init(manifest.path), name: $0.name, enables: $0.enabledTraits) }
        }

        static func products(_ manifest: Census.Reader.Manifest) -> [Census.Product] {
            manifest.evaluation.products.map {
                .init(package: .init(manifest.path), name: $0.name, kind: $0.kind, targets: $0.targets)
            }
        }

        func dependencies(of index: Swift.Int, in graph: Graph) -> [Census.Requirement] {
            let target = sources[index]
            return target.manifest.dependencies.map { dependency in
                let condition = target.manifest.conditions[dependency]
                let kind: Census.Requirement.Kind
                let name: Swift.String
                let from: Package::Package.Name?
                switch dependency {
                case .target(let named):
                    kind = .target
                    name = named.underlying
                    from = nil

                case .product(let named, let package):
                    kind = .product
                    name = named.underlying
                    from = package

                case .byName(let named):
                    kind = graph.sameTarget(named, package: target.package) == nil ? .product : .target
                    name = named
                    from = nil
                }
                return .init(
                    package: package(index),
                    target: target.manifest.name,
                    kind: kind,
                    name: name,
                    provider: from,
                    platforms: condition?.platforms ?? [],
                    traits: condition?.traits.map { $0.sorted() } ?? []
                )
            }
        }

        /// The order of a target's import rows: by module, then by how the import is spelled.
        static func precedes(_ lhs: Census.Import, _ rhs: Census.Import) -> Swift.Bool {
            let left = (lhs.module, lhs.access?.rawValue ?? "", lhs.attributes.joined(separator: ","), lhs.condition, lhs.isExported ? 1 : 0)
            let right = (rhs.module, rhs.access?.rawValue ?? "", rhs.attributes.joined(separator: ","), rhs.condition, rhs.isExported ? 1 : 0)
            return left < right
        }

        /// The order of a target's reference rows: as each row reads, then by the components themselves. Two
        /// references can read alike and differ: a name in backticks may hold dots, so `["A.B"]` and `["A", "B"]` both
        /// read `A.B`.
        static func precedes(_ lhs: Census.Reference, _ rhs: Census.Reference) -> Swift.Bool {
            let left = (lhs.from.description, lhs.member, lhs.written.description, lhs.position, lhs.isGeneric ? 1 : 0)
            let right = (rhs.from.description, rhs.member, rhs.written.description, rhs.position, rhs.isGeneric ? 1 : 0)
            if left != right { return left < right }
            if lhs.from != rhs.from { return lhs.from.components.lexicographicallyPrecedes(rhs.from.components) }
            return lhs.written.chain.components.lexicographicallyPrecedes(rhs.written.chain.components)
        }
    }

    extension Census.Reader.Assembly {
        static func targetIndex(
            manifests: [Census.Reader.Manifest],
            sources: [Census.Reader.Sources]
        ) -> [[Swift.String: Swift.Int]] {
            var index = [[Swift.String: Swift.Int]](repeating: [:], count: manifests.count)
            for (offset, target) in sources.enumerated() where index[target.package][target.name] == nil {
                index[target.package][target.name] = offset
            }
            return index
        }

        /// For each package, the package under the root each declared
        /// dependency names, keyed by lowercased identity.
        func dependencyPackages() -> [[Swift.String: Swift.Int]] {
            var byPath: [Swift.String: Swift.Int] = [:]
            for (offset, manifest) in manifests.enumerated() { byPath[manifest.path] = offset }
            var byOrigin: [Swift.String: [Swift.String]] = [:]
            for revision in revisions.map(\.revision) {
                guard let origin = revision.repository.origin else { continue }
                byOrigin[origin.description.lowercased(), default: []].append(revision.repository.id.underlying)
            }
            func canonical(_ slug: GitHub.Repository.Slug) -> Swift.Int? {
                let lowered = slug.description.lowercased()
                let candidates = (byOrigin[lowered] ?? []).filter { byPath[$0] != nil }
                let preferred =
                    candidates.first { $0.lowercased() == lowered || $0.lowercased().hasSuffix("/" + lowered) }
                    ?? candidates.min { ($0.count, $0) < ($1.count, $1) }
                return preferred.flatMap { byPath[$0] }
            }
            return manifests.map { manifest in
                var result: [Swift.String: Swift.Int] = [:]
                let directory = Census.Reader.absolute(manifest.path, root: root)
                for dependency in manifest.evaluation.dependencies {
                    let found: Swift.Int?
                    switch dependency.source {
                    case .fileSystem(_, let path):
                        found = Self.relative(Self.normalize(path, in: directory), root: root).flatMap { byPath[$0] }

                    case .sourceControl(_, .local(let path), _):
                        found = Self.relative(Self.normalize(path, in: directory), root: root).flatMap { byPath[$0] }

                    case .sourceControl(_, .remote(let uri), _):
                        found = GitHub.Repository.Slug(remote: "\(uri)").flatMap(canonical)

                    case .registry:
                        found = nil
                    }
                    if let found { result[dependency.identity.underlying.lowercased()] = found }
                }
                return result
            }
        }

        static func normalize(_ path: Swift.String, in directory: Swift.String) -> Swift.String {
            let joined = path.hasPrefix("/") ? path : directory + "/" + path
            var components: [Swift.Substring] = []
            for component in joined.split(separator: "/") {
                switch component {
                case ".": continue
                case "..": if !components.isEmpty { components.removeLast() }
                default: components.append(component)
                }
            }
            return "/" + components.joined(separator: "/")
        }

        static func relative(_ path: Swift.String, root: Swift.String) -> Swift.String? {
            if path == root { return "." }
            guard path.hasPrefix(root + "/") else { return nil }
            return Swift.String(path.dropFirst(root.count + 1))
        }

        /// The name a target is imported by: every character that is not a
        /// letter, digit or underscore becomes an underscore.
        static func moduleName(_ target: Swift.String) -> Swift.String {
            var name = Swift.String(
                target.map { $0.isLetter || $0.isNumber || $0 == "_" ? $0 : "_" }
            )
            if name.first?.isNumber == true { name = "_" + name }
            return name
        }

        static func kind(_ source: Package.Dependency.Evaluation.Source) -> Census.Dependency.Kind {
            switch source {
            case .fileSystem: .path
            case .sourceControl(_, .local, _): .local
            case .sourceControl: .url
            case .registry: .registry
            }
        }

        static func location(_ source: Package.Dependency.Evaluation.Source) -> Swift.String {
            switch source {
            case .fileSystem(_, let path): path
            case .sourceControl(_, .local(let path), _): path
            case .sourceControl(_, .remote(let uri), _): "\(uri)"
            case .registry(let identity, _): "\(identity)"
            }
        }

        static func requirement(_ requirement: Package.Requirement?) -> Swift.String {
            guard let requirement else { return "" }
            switch requirement {
            case .from(let version): return "from \(version)"
            case .upToNextMajor(let version): return "upToNextMajor \(version)"
            case .upToNextMinor(let version): return "upToNextMinor \(version)"
            case .range(let range): return "range \(range)"
            case .exact(let version): return "exact \(version)"
            case .branch(let branch): return "branch \(branch)"
            case .revision(let revision): return "revision \(revision)"
            }
        }
    }
#endif
