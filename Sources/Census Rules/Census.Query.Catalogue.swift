#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    public import SQL
    public import Tagged

    extension Census.Query {
        public struct Catalogue: Sendable {
            public let run: Census.Run.ID
            public let graph: Census.Graph

            public init(of run: Census.Run.ID, graph: Census.Graph) {
                self.run = run
                self.graph = graph
            }
        }
    }

    extension Census.Query.Catalogue: SQL::SQL.Transaction {
        public func run(_ connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Catalogue {
            var products: [Census.Package.ID: [Swift.String]] = [:]
            for row in try Census.Catalogue.products(of: run).fetch.all(connection) {
                products[Census.Package.ID(row.package), default: []].append(row.name)
            }
            var descriptions: [Census.Package.ID: Swift.String] = [:]
            for (package, description) in try Census.Revision.Record.descriptions(in: run).fetch.all(connection) {
                if let description { descriptions[Census.Package.ID(package)] = description }
            }
            var placementsByRepository: [Swift.String: Census.Placement.Record] = [:]
            for placement in try Census.Placement.Record.fetch.all(connection) {
                placementsByRepository["\(placement.owner)/\(placement.name.lowercased())"] = placement
            }
            var platforms: [Census.Package.ID: [Swift.String]] = [:]
            var embeddedTargets: [Census.Package.ID: Swift.String] = [:]
            for node in graph.nodes {
                guard let placement = placementsByRepository[node.package.underlying.lowercased()] else { continue }
                if let description = placement.description {
                    descriptions[node.package] = description
                }
                if let stated = placement.platforms {
                    platforms[node.package] = stated.split(separator: ",").map(Swift.String.init)
                }
                if let target = placement.embeddedTarget {
                    embeddedTargets[node.package] = target
                }
            }
            return Census.Catalogue(
                graph,
                products: products,
                descriptions: descriptions,
                platforms: platforms,
                embeddedTargets: embeddedTargets
            )
        }
    }
#endif
