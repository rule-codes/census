#if Reader
    internal import Cardinal
    internal import Census
    internal import Package
    internal import Package_Manager
    internal import Tagged

    extension Census.Reader.Assembly {
        struct Resolution {
            let assembly: Census.Reader.Assembly
            let graph: Graph
            let declarations: [(path: Census.Declaration.Path, target: Swift.Int)]
        }
    }

    extension Census.Reader.Assembly.Resolution {
        func links(
            of written: [(target: Swift.Int, reference: Census.Reference)]
        ) -> (resolved: [Census.Reference.Resolved], unresolved: [Census.Reference.Unresolved]) {
            Self.links(self, of: written)
        }

        static func links(
            _ context: Self,
            of written: [(target: Swift.Int, reference: Census.Reference)]
        ) -> (resolved: [Census.Reference.Resolved], unresolved: [Census.Reference.Unresolved]) {
            let (assembly, graph, declarations) = (context.assembly, context.graph, context.declarations)
            let (sources, files) = (assembly.sources, assembly.files)
            var modules: Swift.Set<Swift.String> = ["Swift", "_Concurrency", "Foundation", "Darwin", "Glibc", "Dispatch"]
            for target in sources { modules.insert(Census.Reader.Assembly.moduleName(target.name)) }
            for (_, _, facts) in files { for imported in facts?.imports ?? [] { modules.insert(imported.module) } }
            let resolver = Census.Reader.Resolver(declarations: declarations, modules: modules)
            var genericParameters: [Swift.String: Swift.Set<Swift.String>] = [:]
            for (_, _, facts) in files {
                for type in facts?.declarations ?? [] where !(type.generics + type.associated).isEmpty {
                    genericParameters[type.path.description, default: []].formUnion(type.generics + type.associated)
                }
            }

            var resolved: [Link: Cardinal] = [:]
            var unresolved: [Miss: Cardinal] = [:]
            var visibility: [Swift.Int: Swift.Set<Swift.Int>] = [:]
            for (target, reference) in written {
                let visible: Swift.Set<Swift.Int>
                if let known = visibility[target] {
                    visible = known
                } else {
                    visible = graph.visible(from: target)
                    visibility[target] = visible
                }
                let from = reference.from.components
                let chain = reference.written.chain.components
                var generic = reference.isGeneric
                if !generic, reference.written.module.isEmpty, let first = chain.first, !from.isEmpty {
                    generic = (1...from.count).contains { length in
                        genericParameters[from.prefix(length).joined(separator: ".")]?.contains(first) ?? false
                    }
                }
                let resolution = resolver.resolve(
                    chain: chain,
                    module: reference.written.module,
                    from: from,
                    generic: generic,
                    visible: visible
                )
                if resolution.candidates.isEmpty {
                    unresolved[.init(target: target, written: reference.written), default: 0] += reference.count
                    continue
                }
                for candidate in resolution.candidates {
                    resolved[
                        .init(
                            target: target,
                            from: reference.from,
                            member: reference.member,
                            position: reference.position,
                            type: candidate.path,
                            declaring: candidate.target,
                            ambiguous: resolution.ambiguous
                        ),
                        default: 0
                    ] += reference.count
                }
            }
            return (
                resolved.sorted { Self.precedes($0.key, $1.key) }.map { link, count in
                    .init(
                        package: assembly.package(link.target),
                        target: sources[link.target].manifest.name,
                        from: link.from,
                        member: link.member,
                        position: link.position,
                        type: link.type,
                        declaring: .init(package: assembly.package(link.declaring), target: sources[link.declaring].manifest.name),
                        isAmbiguous: link.ambiguous,
                        count: count
                    )
                },
                unresolved.sorted { Self.precedes($0.key, $1.key) }.map { miss, count in
                    .init(
                        package: assembly.package(miss.target),
                        target: sources[miss.target].manifest.name,
                        written: miss.written,
                        count: count
                    )
                }
            )
        }

        static func precedes(_ lhs: Link, _ rhs: Link) -> Swift.Bool {
            let left = (lhs.target, lhs.from.description, lhs.position, lhs.type.description, lhs.declaring, lhs.ambiguous ? 1 : 0)
            let right = (rhs.target, rhs.from.description, rhs.position, rhs.type.description, rhs.declaring, rhs.ambiguous ? 1 : 0)
            if left != right { return left < right }
            if lhs.member != rhs.member { return lhs.member < rhs.member }
            return (lhs.from, lhs.type) < (rhs.from, rhs.type)
        }

        static func precedes(_ lhs: Miss, _ rhs: Miss) -> Swift.Bool {
            let (left, right) = (lhs.written.description, rhs.written.description)
            if (lhs.target, left) != (rhs.target, right) { return (lhs.target, left) < (rhs.target, right) }
            return (lhs.written.module, lhs.written.chain) < (rhs.written.module, rhs.written.chain)
        }
    }
#endif
