public import Cardinal
public import Tagged

extension Census {
    public struct Thinning: Hashable, Sendable {
        public let repositories: [Repository]
        public let imports: [Import.Repeated]

        public init(repositories: [Repository], imports: [Import.Repeated]) {
            self.repositories = repositories
            self.imports = imports
        }
    }
}

extension Census.Thinning {
    public static let systemModules: Set<String> = [
        "Foundation", "FoundationEssentials", "FoundationNetworking", "Darwin", "Glibc", "Musl", "WinSDK",
        "Dispatch", "Synchronization", "os", "OSLog",
    ]

    public init(
        targets: [Target],
        imports: [Import],
        libraries: [String: Census.Package.ID],
        depths: [Census.Package.ID: Int]
    ) {
        struct Totals {
            var stated: Census.Repository.Class
            var root: (lines: Int, targets: Int) = (0, 0)
            var leaf: (lines: Int, targets: Int) = (0, 0)
        }

        var byRepository: [Census.Repository.ID: Totals] = [:]
        for row in targets {
            var totals = byRepository[row.repository] ?? Totals(stated: row.class)
            let lines = Int(clamping: row.lines)
            if row.isNested {
                totals.leaf.lines += lines
                totals.leaf.targets += 1
            } else {
                totals.root.lines += lines
                totals.root.targets += 1
            }
            byRepository[row.repository] = totals
        }

        var heavy: [Repository] = []
        for (repository, totals) in byRepository {
            let totalLines = totals.root.lines + totals.leaf.lines
            let totalTargets = totals.root.targets + totals.leaf.targets
            let leafShare = totalLines > 0 ? (totals.leaf.lines * 100) / totalLines : 0
            let signal: String? =
                switch totals.stated {
                case .host:
                    (totalLines >= Limit.heavy || totalTargets > 1) ? "heavy host" : nil

                case .instance:
                    totalLines >= Limit.heavy ? "heavy instance" : nil

                case .product, .statuteComposition, .film:
                    (totals.leaf.lines >= Limit.leaf && leafShare >= Limit.share)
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
                        root: .init(lines: Cardinal(UInt(max(0, totals.root.lines))), targets: Cardinal(UInt(max(0, totals.root.targets)))),
                        leaf: .init(lines: Cardinal(UInt(max(0, totals.leaf.lines))), targets: Cardinal(UInt(max(0, totals.leaf.targets)))),
                        signal: signal
                    )
                )
            }
        }
        heavy.sort { first, second in
            let firstTotal = Int(clamping: first.leaf.lines) + (first.class == .host || first.class == .instance ? Int(clamping: first.root.lines) : 0)
            let secondTotal = Int(clamping: second.leaf.lines) + (second.class == .host || second.class == .instance ? Int(clamping: second.root.lines) : 0)
            if firstTotal != secondTotal { return firstTotal > secondTotal }
            return first.repository.underlying.utf8.lexicographicallyPrecedes(second.repository.underlying.utf8)
        }

        struct ImportTotals {
            var kind: Import.Repeated.Kind
            var depth: Cardinal?
            var repositories: Set<Census.Repository.ID> = []
            var targets: Set<String> = []
            var files: Int = 0
        }

        var byModule: [String: ImportTotals] = [:]
        for row in imports {
            let classification: (Import.Repeated.Kind, Cardinal?)? =
                if Self.systemModules.contains(row.module) || Census.Import.frameworks.contains(row.module) {
                    (.framework, nil)
                } else if let owner = libraries[row.module],
                    let depth = depths[owner],
                    depth <= Limit.depth
                {
                    (.library, Cardinal(UInt(max(0, depth))))
                } else {
                    nil
                }
            guard let (kind, depth) = classification else { continue }
            var totals = byModule[row.module] ?? ImportTotals(kind: kind, depth: depth)
            totals.repositories.insert(row.repository)
            totals.targets.insert("\(row.repository.underlying)\u{0}\(row.target)")
            totals.files += Int(clamping: row.files)
            byModule[row.module] = totals
        }

        var repeated: [Import.Repeated] = []
        for (module, totals) in byModule where totals.repositories.count >= 2 {
            let sortedRepos = totals.repositories.sorted {
                $0.underlying.utf8.lexicographicallyPrecedes($1.underlying.utf8)
            }
            repeated.append(
                Import.Repeated(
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

    public func filtered(
        hiding hidden: (Census.Repository.ID) -> Bool,
        repository: Census.Repository.ID? = nil
    ) -> Self {
        Self.filtered(self, hiding: hidden, repository: repository)
    }

    static func filtered(
        _ thinning: Self,
        hiding hidden: (Census.Repository.ID) -> Bool,
        repository: Census.Repository.ID?
    ) -> Self {
        let lowered = repository?.underlying.lowercased()
        let keptRepos = thinning.repositories.filter { entry in
            guard !hidden(entry.repository) else { return false }
            if let lowered { return entry.repository.underlying.lowercased() == lowered }
            return true
        }
        let keptImports = thinning.imports.compactMap { entry -> Import.Repeated? in
            let visible = entry.repositories.filter { !hidden($0) }
            guard visible.count >= 2 else { return nil }
            if let lowered, !visible.contains(where: { $0.underlying.lowercased() == lowered }) {
                return nil
            }
            return Import.Repeated(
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
