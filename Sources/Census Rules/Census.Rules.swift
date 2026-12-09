#if Rules
    public import Census
    import Census_SQL
    public import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    public import Tagged

    extension Census {
        /// The fleet rules asked of a census database, over one run. A rule is answered by its one statement, or, for
        /// `package cycle` and `kind package`, by ``Census/Graph`` over the rows of three statements. When a run's
        /// derived catalogue and findings are stored (`runDerived`), reads answer directly from those indexed tables.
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
                if try Self.isDerived(asked, on: connection) {
                    return try Self.derivedFindings(of: rules, in: asked, on: connection)
                }
                return try Self.findings(of: rules, in: asked, on: connection)
            }
        }
    }

    extension Census.Rules {
        /// The most rows one insert carries, so that its bindings stay under every engine's limit.
        static var batch: Int { 500 }

        /// The run ingested last.
        public static func latest(on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable) throws(ISO.`9075`.Error) -> Census.Run.ID? {
            try Census.Run.Record.select { $0.id.max() }.fetch.one(connection).flatMap { $0 }.map { Census.Run.ID($0) }
        }

        /// Whether `run`'s derived catalogue and findings are stored.
        public static func isDerived(
            _ run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Swift.Bool {
            try Census.Run.Derived.where { $0.run.eq(run.underlying) }.fetch.count(connection) > 0
        }

        /// Derives and stores `run`'s catalogue and rule findings in `runCatalogue`, `runFindings` and `runDerived`,
        /// replacing any earlier derived rows of `run`.
        public static func derive(
            run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            let graph = try Self.graph(of: run, on: connection)
            let catalogue = try Self.catalogue(of: run, graph: graph, on: connection)
            let findings = try Self.findings(of: Census.Rule.allCases, in: run, on: connection, graph: graph)
            try #sql("DELETE FROM \(Census.Catalogue.Record.self) WHERE \"run\" = \(bind: run.underlying)", as: Void.self).execute(connection)
            try #sql("DELETE FROM \(Census.Finding.Stored.self) WHERE \"run\" = \(bind: run.underlying)", as: Void.self).execute(connection)
            try #sql("DELETE FROM \(Census.Run.Derived.self) WHERE \"run\" = \(bind: run.underlying)", as: Void.self).execute(connection)
            var seen: Swift.Set<Swift.String> = []
            let unique = catalogue.entries.filter { seen.insert($0.repository.underlying).inserted }
            try Self.insert(unique.map { Census.Catalogue.Record($0, run: run) }, on: connection)
            try Self.insert(findings.map { Census.Finding.Stored($0, run: run) }, on: connection)
            try Census.Run.Derived.insert { Census.Run.Derived(run: run) }.execute(connection)
        }

        /// Removes all stored derived rows across every run (for instance when placements change).
        public static func clearDerived(
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            try #sql("DELETE FROM \(Census.Catalogue.Record.self)", as: Void.self).execute(connection)
            try #sql("DELETE FROM \(Census.Finding.Stored.self)", as: Void.self).execute(connection)
            try #sql("DELETE FROM \(Census.Run.Derived.self)", as: Void.self).execute(connection)
        }

        /// Removes stored derived rows for runs older than `oldest`.
        public static func pruneDerived(
            before oldest: Swift.Int,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            try #sql("DELETE FROM \(Census.Catalogue.Record.self) WHERE \"run\" < \(bind: oldest)", as: Void.self).execute(connection)
            try #sql("DELETE FROM \(Census.Finding.Stored.self) WHERE \"run\" < \(bind: oldest)", as: Void.self).execute(connection)
            try #sql("DELETE FROM \(Census.Run.Derived.self) WHERE \"run\" < \(bind: oldest)", as: Void.self).execute(connection)
        }

        static func insert<Row: SQL::SQL.Table>(
            _ rows: [Row],
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) where Row.QueryOutput == Row {
            var start = rows.startIndex
            while start < rows.endIndex {
                let end = min(start + batch, rows.endIndex)
                try Row.insert { Array(rows[start..<end]) }.execute(connection)
                start = end
            }
        }

        /// Reads stored findings of `run` for `rules`, in the order `rules` names.
        static func derivedFindings(
            of rules: [Census.Rule],
            in run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> [Census.Finding] {
            let stored = try Census.Finding.Stored.where { $0.run.eq(run.underlying) }.fetch.all(connection).compactMap(Census.Finding.init)
            var byRule: [Census.Rule: [Census.Finding]] = [:]
            for finding in stored { byRule[finding.rule, default: []].append(finding) }
            var result: [Census.Finding] = []
            for rule in rules {
                if let group = byRule[rule] { result += Census.Rule.ordered(group) }
            }
            return result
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

        /// Computes the catalogue of `run` from `graph`, reading products, revision descriptions and placements once.
        static func catalogue(
            of run: Census.Run.ID,
            graph: Census.Graph,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Catalogue {
            var products: [Census.Package.ID: [String]] = [:]
            for row in try Census.Catalogue.products(of: run).fetch.all(connection) {
                products[Census.Package.ID(row.package), default: []].append(row.name)
            }
            var descriptions: [Census.Package.ID: String] = [:]
            let revisionDescriptions = try #sql(
                """
                SELECT r."repository" AS "package", r."description" AS "name"
                FROM \(Census.Revision.Record.self) r
                JOIN \(Census.Run.Member.self) m ON m."revision" = r."id" AND m."run" = \(bind: run.underlying)
                WHERE r."description" IS NOT NULL
                """,
                as: Census.Catalogue.Row.self
            )
            .fetch.all(connection)
            for row in revisionDescriptions {
                descriptions[Census.Package.ID(row.package)] = row.name
            }
            var placementsByRepository: [String: Census.Placement.Record] = [:]
            for placement in try Census.Placement.Record.fetch.all(connection) {
                placementsByRepository["\(placement.owner)/\(placement.name.lowercased())"] = placement
            }
            var platforms: [Census.Package.ID: [String]] = [:]
            var embeddedTargets: [Census.Package.ID: String] = [:]
            for node in graph.nodes {
                guard let placement = placementsByRepository[node.package.underlying.lowercased()] else { continue }
                if let description = placement.description {
                    descriptions[node.package] = description
                }
                if let stated = placement.platforms {
                    platforms[node.package] = stated.split(separator: ",").map(String.init)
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
                if try Self.isDerived(asked, on: connection) {
                    let rows = try Census.Catalogue.Record.where { $0.run.eq(asked.underlying) }.fetch.all(connection)
                    return Census.Catalogue(rows.compactMap(Census.Catalogue.Entry.init))
                }
                return try Self.catalogue(of: asked, graph: try Self.structure(of: asked, on: connection), on: connection)
            }
        }

        /// One entry of the catalogue of `run`, or of the latest run when none is named; nil when absent.
        public func entry(of repository: Census.Repository.ID, in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Catalogue.Entry? {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return nil }
                if try Self.isDerived(asked, on: connection) {
                    let lowered = repository.underlying.lowercased()
                    let row = try #sql(
                        """
                        SELECT "run", "repository", "class", "depth", "description", "platforms", "embeddedTarget", "products", "takes", "taken"
                        FROM \(Census.Catalogue.Record.self)
                        WHERE "run" = \(bind: asked.underlying) AND LOWER("repository") = \(bind: lowered)
                        LIMIT 1
                        """,
                        as: Census.Catalogue.Record.self
                    )
                    .fetch.one(connection)
                    return row.flatMap(Census.Catalogue.Entry.init)
                }
                return try Self.catalogue(of: asked, graph: try Self.structure(of: asked, on: connection), on: connection).entry(of: repository)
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
        /// What every rule finds in `run`, or in the latest run when none is named, and the depth of each package of
        /// its graph: reads the stored derived tables when present, without recomputing the graph or kind candidates.
        public func work(
            in run: Census.Run.ID? = nil
        ) async throws(ISO.`9075`.Error) -> (findings: [Census.Finding], depths: [Census.Package.ID: Swift.Int]) {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return ([], [:]) }
                if try Self.isDerived(asked, on: connection) {
                    let findings = try Self.derivedFindings(of: Census.Rule.allCases, in: asked, on: connection)
                    let rows = try Census.Catalogue.Record
                        .where { $0.run.eq(asked.underlying) }
                        .select { ($0.repository, $0.depth) }
                        .fetch.all(connection)
                    var depths: [Census.Package.ID: Swift.Int] = [:]
                    depths.reserveCapacity(rows.count)
                    for (repository, depth) in rows {
                        depths[Census.Package.ID(repository)] = depth
                    }
                    return (findings, depths)
                }
                let graph = try Self.graph(of: asked, on: connection)
                return (try Self.findings(of: Census.Rule.allCases, in: asked, on: connection, graph: graph), graph.depths)
            }
        }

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
                if try Self.isDerived(asked, on: connection) {
                    let findings = try Self.derivedFindings(of: Census.Rule.allCases, in: asked, on: connection)
                    return (findings, graph.kinds, graph.depths)
                }
                return (try Self.findings(of: Census.Rule.allCases, in: asked, on: connection, graph: graph), graph.kinds, graph.depths)
            }
        }

        /// Top-layer thinning opportunities of `run`, or of the latest run when none is named: top-heavy downstream
        /// repositories and low-level modules imported repeatedly across downstream repositories. Empty when no run is
        /// stored.
        public func thinning(in run: Census.Run.ID? = nil) async throws(ISO.`9075`.Error) -> Census.Thinning {
            try await database.read { connection throws(ISO.`9075`.Error) in
                let asked = if let run { run } else { try Self.latest(on: connection) }
                guard let asked else { return Census.Thinning(repositories: [], imports: []) }
                return try Self.thinning(of: asked, on: connection)
            }
        }

        /// Top-layer thinning opportunities of `run`.
        public static func thinning(
            of run: Census.Run.ID,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) -> Census.Thinning {
            let targets = try Census.Thinning.targets(of: run).fetch.all(connection).compactMap(Census.Thinning.TargetRow.init)
            let imports = try Census.Thinning.imports(of: run).fetch.all(connection).map(Census.Thinning.ImportRow.init)
            var libraryModules: [String: Census.Package.ID] = [:]
            for row in try Census.Thinning.libraryModules(of: run).fetch.all(connection) {
                libraryModules[row.module] = Census.Package.ID(row.package)
            }
            let depths: [Census.Package.ID: Swift.Int]
            if try Self.isDerived(run, on: connection) {
                let rows = try Census.Catalogue.Record
                    .where { $0.run.eq(run.underlying) }
                    .select { ($0.repository, $0.depth) }
                    .fetch.all(connection)
                var mapped: [Census.Package.ID: Swift.Int] = [:]
                mapped.reserveCapacity(rows.count)
                for (repository, depth) in rows {
                    mapped[Census.Package.ID(repository)] = depth
                }
                depths = mapped
            } else {
                depths = try Self.structure(of: run, on: connection).depths
            }
            return Census.Thinning(targets: targets, imports: imports, libraryModules: libraryModules, depths: depths)
        }
    }
#endif
