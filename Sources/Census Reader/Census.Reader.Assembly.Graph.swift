#if Reader
    internal import Census
    internal import Package_Manager

    extension Census.Reader.Assembly {
        struct Graph {
            let manifests: [Census.Reader.Manifest]
            let sources: [Census.Reader.Sources]
            let targetIndex: [[Swift.String: Swift.Int]]
            let dependencyPackages: [[Swift.String: Swift.Int]]
        }
    }

    extension Census.Reader.Assembly.Graph {
        func sameTarget(_ name: Swift.String, package: Swift.Int) -> Swift.Int? {
            Self.sameTarget(self, name, package: package)
        }

        func product(_ name: Swift.String, in package: Swift.Int) -> [Swift.Int] {
            Self.product(self, name, in: package)
        }

        func direct(_ target: Swift.Int) -> [Swift.Int] {
            Self.direct(self, target)
        }

        func visible(from target: Swift.Int) -> Swift.Set<Swift.Int> {
            Self.visible(self, from: target)
        }

        static func sameTarget(_ graph: Self, _ name: Swift.String, package: Swift.Int) -> Swift.Int? {
            graph.targetIndex[package][name]
        }

        static func product(_ graph: Self, _ name: Swift.String, in package: Swift.Int) -> [Swift.Int] {
            guard let product = graph.manifests[package].evaluation.products.first(where: { $0.name.underlying == name })
            else { return [] }
            return product.targets.compactMap { graph.targetIndex[package][$0.underlying] }
        }

        static func direct(_ graph: Self, _ target: Swift.Int) -> [Swift.Int] {
            let package = graph.sources[target].package
            var result: [Swift.Int] = []
            for dependency in graph.sources[target].manifest.dependencies {
                switch dependency {
                case .target(let name):
                    if let found = graph.sameTarget(name.underlying, package: package) { result.append(found) }

                case .byName(let name):
                    if let found = graph.sameTarget(name, package: package) {
                        result.append(found)
                    } else {
                        for other in graph.dependencyPackages[package].values { result += graph.product(name, in: other) }
                    }

                case .product(let name, let from):
                    let token = from.underlying.lowercased()
                    let other =
                        graph.dependencyPackages[package][token]
                        ?? graph.dependencyPackages[package].values.first {
                            graph.manifests[$0].evaluation.name.underlying.lowercased() == token
                        }
                    if let other { result += graph.product(name.underlying, in: other) }
                }
            }
            return result
        }

        static func visible(_ graph: Self, from target: Swift.Int) -> Swift.Set<Swift.Int> {
            var seen: Swift.Set<Swift.Int> = [target]
            var stack = [target]
            while let next = stack.popLast() {
                for dependency in graph.direct(next) where seen.insert(dependency).inserted {
                    stack.append(dependency)
                }
            }
            return seen
        }
    }
#endif
