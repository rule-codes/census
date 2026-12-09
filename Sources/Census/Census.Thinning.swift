public import Cardinal
public import Tagged

extension Census {
    /// Top-layer thinning opportunities of a run: top-heavy downstream repositories (leaves, hosts, instances) and
    /// low-level modules imported repeatedly across downstream repositories.
    public struct Thinning: Hashable, Sendable {
        public let repositories: [Repository]
        public let imports: [RepeatedImport]

        public init(repositories: [Repository], imports: [RepeatedImport]) {
            self.repositories = repositories
            self.imports = imports
        }
    }
}

extension Census.Thinning {
    /// A target row of a downstream repository read from a run.
    public struct TargetRow: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let `class`: Census.Repository.Class
        public let isNested: Bool
        public let target: String
        public let files: Cardinal
        public let lines: Cardinal

        public init(
            repository: Census.Repository.ID,
            class stated: Census.Repository.Class,
            isNested: Bool,
            target: String,
            files: Cardinal,
            lines: Cardinal
        ) {
            self.repository = repository
            self.class = stated
            self.isNested = isNested
            self.target = target
            self.files = files
            self.lines = lines
        }
    }

    /// An import row of a downstream repository read from a run.
    public struct ImportRow: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let target: String
        public let module: String
        public let files: Cardinal

        public init(repository: Census.Repository.ID, target: String, module: String, files: Cardinal) {
            self.repository = repository
            self.target = target
            self.module = module
            self.files = files
        }
    }

    /// Low-level system or Foundation modules that signal upstream extraction when imported across multiple downstream
    /// repositories.
    public static let systemModules: Set<String> = [
        "Foundation", "FoundationEssentials", "FoundationNetworking", "Darwin", "Glibc", "Musl", "WinSDK",
        "Dispatch", "Synchronization", "os", "OSLog",
    ]

    /// Minimum lines in nested leaves before a product is flagged leaf-heavy.
    public static let leafLineFloor: Int = 200
    /// Minimum percentage of lines in nested leaves before a product is flagged leaf-heavy.
    public static let leafSharePercentFloor: Int = 35
    /// Minimum shipped lines before a host or instance repository is flagged heavy.
    public static let thinRepositoryLineFloor: Int = 300
    /// Maximum dependency depth of a placed library treated as low-level for repeated-import signals.
    public static let lowLibraryDepthCeiling: Int = 1

    /// Computes thinning signals from a run's downstream targets, downstream imports, library module owners and
    /// package depths.
    public init(
        targets: [TargetRow],
        imports: [ImportRow],
        libraryModules: [String: Census.Package.ID],
        depths: [Census.Package.ID: Int]
    ) {
        struct Totals {
            var stated: Census.Repository.Class
            var rootLines: Int = 0
            var leafLines: Int = 0
            var rootTargets: Int = 0
            var leafTargets: Int = 0
        }

        var byRepository: [Census.Repository.ID: Totals] = [:]
        for row in targets {
            var totals = byRepository[row.repository] ?? Totals(stated: row.class)
            let lines = Int(clamping: row.lines)
            if row.isNested {
                totals.leafLines += lines
                totals.leafTargets += 1
            } else {
                totals.rootLines += lines
                totals.rootTargets += 1
            }
            byRepository[row.repository] = totals
        }

        var heavy: [Repository] = []
        for (repository, totals) in byRepository {
            let totalLines = totals.rootLines + totals.leafLines
            let totalTargets = totals.rootTargets + totals.leafTargets
            let leafShare = totalLines > 0 ? (totals.leafLines * 100) / totalLines : 0
            let signal: String? =
                switch totals.stated {
                case .host:
                    (totalLines >= Self.thinRepositoryLineFloor || totalTargets > 1) ? "heavy host" : nil
                case .instance:
                    totalLines >= Self.thinRepositoryLineFloor ? "heavy instance" : nil
                case .product, .statuteComposition, .film:
                    (totals.leafLines >= Self.leafLineFloor && leafShare >= Self.leafSharePercentFloor)
                        ? "leaf-heavy (\(leafShare)% in leaves)"
                        : nil
                default:
                    nil
                }
            if let signal {
                heavy.append(
                    Repository(
                        repository: repository,
                        class: totals.stated,
                        rootLines: Cardinal(UInt(max(0, totals.rootLines))),
                        leafLines: Cardinal(UInt(max(0, totals.leafLines))),
                        rootTargets: Cardinal(UInt(max(0, totals.rootTargets))),
                        leafTargets: Cardinal(UInt(max(0, totals.leafTargets))),
                        signal: signal
                    )
                )
            }
        }
        heavy.sort { first, second in
            let firstTotal = Int(clamping: first.leafLines) + (first.class == .host || first.class == .instance ? Int(clamping: first.rootLines) : 0)
            let secondTotal = Int(clamping: second.leafLines) + (second.class == .host || second.class == .instance ? Int(clamping: second.rootLines) : 0)
            if firstTotal != secondTotal { return firstTotal > secondTotal }
            return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
        }

        struct ImportTotals {
            var kind: RepeatedImport.Kind
            var depth: Int?
            var repositories: Set<Census.Repository.ID> = []
            var targets: Set<String> = []
            var files: Int = 0
        }

        var byModule: [String: ImportTotals] = [:]
        for row in imports {
            let classification: (RepeatedImport.Kind, Int?)?
            if Self.systemModules.contains(row.module) || Census.Import.frameworks.contains(row.module) {
                classification = (.framework, nil)
            } else if let owner = libraryModules[row.module],
                let depth = depths[owner],
                depth <= Self.lowLibraryDepthCeiling
            {
                classification = (.library, depth)
            } else {
                classification = nil
            }
            guard let (kind, depth) = classification else { continue }
            var totals = byModule[row.module] ?? ImportTotals(kind: kind, depth: depth)
            totals.repositories.insert(row.repository)
            totals.targets.insert("\(row.repository.underlying)\u{0}\(row.target)")
            totals.files += Int(clamping: row.files)
            byModule[row.module] = totals
        }

        var repeated: [RepeatedImport] = []
        for (module, totals) in byModule where totals.repositories.count >= 2 {
            let sortedRepos = totals.repositories.sorted {
                $0.underlying.utf8.lexicographicallyPrecedes($1.underlying.utf8)
            }
            repeated.append(
                RepeatedImport(
                    module: module,
                    kind: totals.kind,
                    depth: totals.depth,
                    repositories: sortedRepos,
                    targets: Cardinal(UInt(totals.targets.count)),
                    files: Cardinal(UInt(max(0, totals.files)))
                )
            )
        }
        repeated.sort { first, second in
            if first.repositories.count != second.repositories.count {
                return first.repositories.count > second.repositories.count
            }
            if first.files != second.files { return first.files > second.files }
            return first.module.utf8.lexicographicallyPrecedes(second.module.utf8)
        }

        self.init(repositories: heavy, imports: repeated)
    }

    /// Returns a copy with hidden repositories removed, and optionally filtered to one repository.
    public func filtered(
        hiding hidden: (Census.Repository.ID) -> Bool,
        repository: Census.Repository.ID? = nil
    ) -> Self {
        let lowered = repository?.underlying.lowercased()
        let keptRepos = repositories.filter { entry in
            guard !hidden(entry.repository) else { return false }
            if let lowered { return entry.repository.underlying.lowercased() == lowered }
            return true
        }
        let keptImports = imports.compactMap { entry -> RepeatedImport? in
            let visible = entry.repositories.filter { !hidden($0) }
            guard visible.count >= 2 else { return nil }
            if let lowered, !visible.contains(where: { $0.underlying.lowercased() == lowered }) {
                return nil
            }
            return RepeatedImport(
                module: entry.module,
                kind: entry.kind,
                depth: entry.depth,
                repositories: visible,
                targets: entry.targets,
                files: entry.files
            )
        }
        return Self(repositories: keptRepos, imports: keptImports)
    }
}
