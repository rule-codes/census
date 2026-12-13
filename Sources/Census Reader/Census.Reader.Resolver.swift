#if Reader
    public import Census

    extension Census.Reader {
        public struct Resolver: Sendable {
            let index: [Swift.String: [Candidate]]
            let prefixes: [Swift.String: Swift.Set<Swift.Int>]
            let modules: Swift.Set<Swift.String>

            public init(
                declarations: [(path: Census.Declaration.Path, target: Swift.Int)],
                modules: Swift.Set<Swift.String>
            ) {
                let topLevel = Swift.Set(declarations.map(\.path.components).filter { $0.count == 1 }.map { $0[0] })
                let strippable = modules.subtracting(topLevel)
                var index: [Swift.String: [Candidate]] = [:]
                var prefixes: [Swift.String: Swift.Set<Swift.Int>] = [:]
                for declaration in declarations where !declaration.path.components.isEmpty {
                    let path = declaration.path.components
                    let candidate = Candidate(path: declaration.path, target: declaration.target)
                    var keys = [path]
                    if path.count > 1, strippable.contains(path[0]) {
                        keys.append(Swift.Array(path.dropFirst()))
                    }
                    for key in keys {
                        let joined = key.joined(separator: ".")
                        let known = index[joined]?.contains {
                            $0.target == candidate.target && $0.path.description == candidate.path.description
                        }
                        if known != true { index[joined, default: []].append(candidate) }
                        var prefix = ""
                        for component in key {
                            prefix = prefix.isEmpty ? component : prefix + "." + component
                            prefixes[prefix, default: []].insert(declaration.target)
                        }
                    }
                }
                self.index = index
                self.prefixes = prefixes
                self.modules = strippable
            }
        }
    }

    extension Census.Reader.Resolver {
        func resolve(
            chain written: [Swift.String],
            module: Swift.String = "",
            from: [Swift.String],
            generic: Swift.Bool = false,
            visible: Swift.Set<Swift.Int>
        ) -> Census.Reader.Resolution {
            Self.resolve(self, chain: written, module: module, from: from, generic: generic, visible: visible)
        }

        func lookup(
            _ chain: [Swift.String],
            from: [Swift.String],
            visible: Swift.Set<Swift.Int>
        ) -> [Census.Reader.Candidate]? {
            Self.lookup(self, chain, from: from, visible: visible)
        }

        static func resolve(
            _ resolver: Self,
            chain written: [Swift.String],
            module: Swift.String,
            from: [Swift.String],
            generic: Swift.Bool,
            visible: Swift.Set<Swift.Int>
        ) -> Census.Reader.Resolution {
            guard !generic, let first = written.first else { return .init(candidates: []) }
            var chain = written
            if first == "Self" {
                guard !from.isEmpty else { return .init(candidates: []) }
                chain = from + chain.dropFirst()
            }
            if let found = resolver.lookup(chain, from: from, visible: visible) { return .init(candidates: found) }
            if chain.count > 1, resolver.modules.contains(chain[0]) {
                if let found = resolver.lookup(Swift.Array(chain.dropFirst()), from: from, visible: visible) {
                    return .init(candidates: found)
                }
            }
            return .init(candidates: [])
        }

        static func lookup(
            _ resolver: Self,
            _ chain: [Swift.String],
            from: [Swift.String],
            visible: Swift.Set<Swift.Int>
        ) -> [Census.Reader.Candidate]? {
            var scope = from
            while true {
                let head = (scope + [chain[0]]).joined(separator: ".")
                if let declaring = resolver.prefixes[head], Self.intersects(declaring, visible) {
                    for length in Swift.stride(from: chain.count, through: 1, by: -1) {
                        let key = (scope + chain.prefix(length)).joined(separator: ".")
                        let found = (resolver.index[key] ?? []).filter { visible.contains($0.target) }
                        if !found.isEmpty { return Self.perTarget(found) }
                    }
                    return nil
                }
                guard !scope.isEmpty else { return nil }
                scope.removeLast()
            }
        }

        static func intersects(_ lhs: Swift.Set<Swift.Int>, _ rhs: Swift.Set<Swift.Int>) -> Swift.Bool {
            lhs.count < rhs.count ? lhs.contains(where: rhs.contains) : rhs.contains(where: lhs.contains)
        }

        static func perTarget(_ candidates: [Census.Reader.Candidate]) -> [Census.Reader.Candidate] {
            var seen = Swift.Set<Swift.Int>()
            return candidates.filter { seen.insert($0.target).inserted }.sorted { $0.target < $1.target }
        }
    }
#endif
