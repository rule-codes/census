#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    import SQL
    public import Tagged

    extension Census {
        /// The fleet rules asked of a census database, over one run. A rule is answered by its one statement, or, for
        /// `package cycle` and `kind package`, by ``Census/Graph`` over the rows of three statements. Nothing a rule finds
        /// is stored.
        public struct Rules<Database: ISO.`9075`.Reader>: Sendable {
            public let database: Database

            public init(_ database: Database) {
                self.database = database
            }
        }
    }

    extension Census.Rules {
        /// What `rules` find in `run`, or in the latest run when none is named; nothing when no run is stored.
        public func findings(
            of rules: [Census.Rule] = Census.Rule.allCases,
            in run: Census.Run.ID? = nil
        ) async throws(ISO.`9075`.Error) -> [Census.Finding] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return [] }
                return try Self.findings(of: rules, in: asked, on: connection)
            }
        }
    }

    extension Census.Rules {
        /// The run ingested last.
        public static func latest(on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.ID? {
            try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }.map { Census.Run.ID($0) }
        }

        /// What each of `rules` finds in `run`, rule by rule in the order given, and each rule's findings in the rule's
        /// own order. The graph is read once, when the first rule that needs it is asked, unless already given.
        public static func findings(
            of rules: [Census.Rule],
            in run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable,
            graph preloaded: Census.Graph? = nil
        ) throws(ISO.`9075`.Error) -> [Census.Finding] {
            var findings: [Census.Finding] = []
            var graph: Census.Graph? = preloaded
            var traits: Census.Traits?
            for rule in rules {
                if let statement = Census.Rule.statement(for: rule, in: run) {
                    findings += Census.Rule.ordered(try statement.fetch.all(connection).compactMap(Census.Finding.init))
                } else if rule == .unnamedTrait || rule == .unneededTrait {
                    let read = if let traits { traits } else { try Self.traits(of: run, on: connection) }
                    traits = read
                    findings += Census.Rule.ordered(read.findings(of: rule))
                } else {
                    let read = if let graph { graph } else { try Self.graph(of: run, on: connection) }
                    graph = read
                    findings += Census.Rule.ordered(read.findings(of: rule))
                }
            }
            return findings
        }

        /// The graph of `run`'s libraries, read by its three statements.
        public static func graph(
            of run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Graph {
            .init(
                nodes: try Census.Graph.nodes(of: run).fetch.all(connection).compactMap(Census.Node.init),
                edges: try Census.Graph.edges(of: run).fetch.all(connection).map(Census.Edge.init),
                candidates: try Census.Graph.candidates(of: run).fetch.all(connection).map(Census.Candidate.init)
            )
        }

        /// The nodes and edges of `run`'s libraries without kind candidates: enough for the catalogue and depths.
        public static func structure(
            of run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Graph {
            .init(
                nodes: try Census.Graph.nodes(of: run).fetch.all(connection).compactMap(Census.Node.init),
                edges: try Census.Graph.edges(of: run).fetch.all(connection).map(Census.Edge.init),
                candidates: []
            )
        }

        /// What the trait rules read of `run`, by its six statements.
        public static func traits(
            of run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Traits {
            .init(
                dependencies: try Census.Traits.dependencies(of: run).fetch.all(connection),
                requirements: try Census.Traits.requirements(of: run).fetch.all(connection),
                targets: try Census.Traits.targets(of: run).fetch.all(connection),
                products: try Census.Traits.products(of: run).fetch.all(connection),
                traits: try Census.Traits.traits(of: run).fetch.all(connection),
                exports: try Census.Traits.exports(of: run).fetch.all(connection)
            )
        }

        /// Every kind package of `run` and where it stands, by package and then by parent, in the order of their
        /// bytes.
        public static func kinds(
            in run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> [Census.Kind] {
            try graph(of: run, on: connection).kinds
        }
    }

    extension Census.Rules {
        /// What each manifest of `run`, or of the latest run, asks of each dependency the run holds, and what it has
        /// to; nothing when no run is stored.
        public func traits(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Traits.Derived] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return [] }
                return try Self.traits(of: asked, on: connection).derived
            }
        }
    }

    extension Census.Rules {
        /// The catalogue of `run`, or of the latest run when none is named: its placed libraries with what each takes,
        /// what takes it and the library products it vends; empty when no run is stored.
        public func catalogue(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Catalogue {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return Census.Catalogue([]) }
                var products: [Census.Package.ID: [String]] = [:]
                for row in try Census.Catalogue.products(of: asked).fetch.all(connection) {
                    products[Census.Package.ID(row.package), default: []].append(row.name)
                }
                var descriptions: [Census.Package.ID: String] = [:]
                for row in try Census.Catalogue.descriptions(of: asked).fetch.all(connection) {
                    descriptions[Census.Package.ID(row.package)] = row.name
                }
                var platforms: [Census.Package.ID: [String]] = [:]
                for row in try Census.Catalogue.platforms(of: asked).fetch.all(connection) {
                    platforms[Census.Package.ID(row.package)] = row.name.split(separator: ",").map(String.init)
                }
                var embeddedTargets: [Census.Package.ID: String] = [:]
                for row in try Census.Catalogue.embedded(of: asked).fetch.all(connection) {
                    embeddedTargets[Census.Package.ID(row.package)] = row.name
                }
                return Census.Catalogue(
                    try Self.structure(of: asked, on: connection),
                    products: products,
                    descriptions: descriptions,
                    platforms: platforms,
                    embeddedTargets: embeddedTargets
                )
            }
        }
    }

    extension Census.Rules {
        /// Every kind package of `run`, or of the latest run when none is named, and where it stands; nothing when no
        /// run is stored.
        public func kinds(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> [Census.Kind] {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return [] }
                return try Self.kinds(in: asked, on: connection)
            }
        }
    }

    extension Census.Rules {
        /// What every rule finds in `run`, or in the latest run when none is named, where its kinds stand, and the depth
        /// of each package of its graph: read in one transaction, so the answers are of one run and one state of the
        /// database. Nothing when no run is stored.
        public func worklist(
            in run: Census.Run.ID? = nil
        ) async throws(ISO.`9075`.Error) -> (findings: [Census.Finding], kinds: [Census.Kind], depths: [Census.Package.ID: Swift.Int]) {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return ([], [], [:]) }
                let graph = try Self.graph(of: asked, on: connection)
                return (try Self.findings(of: Census.Rule.allCases, in: asked, on: connection, graph: graph), graph.kinds, graph.depths)
            }
        }
    }
#endif
