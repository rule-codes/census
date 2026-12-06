#if SQL
    public import Census
    import JSON
    import Package
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Traits {
        /// The rows of the statements the trait rules read.
        public enum Row {}
    }

    extension Census.Traits.Row {
        /// A row of ``Census/Traits/dependencies(of:)``.
        @Selection
        public struct Dependency: Equatable, Sendable {
            public let package: String
            public let identity: String
            public let traits: String
            public let conditions: String
            public let source: String?
        }

        /// A row of ``Census/Traits/requirements(of:)``.
        @Selection
        public struct Requirement: Equatable, Sendable {
            public let package: String
            public let target: String
            public let kind: String
            public let name: String
            public let provider: String?
            public let traits: String
        }

        /// A row of ``Census/Traits/targets(of:)``.
        @Selection
        public struct Target: Equatable, Sendable {
            public let package: String
            public let name: String
            public let gates: String
            public let reads: String
        }

        /// A row of ``Census/Traits/products(of:)``.
        @Selection
        public struct Product: Equatable, Sendable {
            public let package: String
            public let name: String
            public let targets: String
        }

        /// A row of ``Census/Traits/traits(of:)``.
        @Selection
        public struct Trait: Equatable, Sendable {
            public let package: String
            public let name: String
            public let enables: String
        }

        /// A row of ``Census/Traits/exports(of:)``.
        @Selection
        public struct Export: Equatable, Sendable {
            public let package: String
            public let target: String
            public let module: String
        }
    }

    extension Census.Traits {
        /// The dependencies of every package of `run` but a fixture, each with the root package of the run its
        /// repository holds, or null.
        public static func dependencies(of run: Census.Run.ID) -> SQL.Expression<Row.Dependency> {
            #sql(
                """
                SELECT d."package" AS "package", d."identity" AS "identity", d."traits" AS "traits",
                    d."conditions" AS "conditions", s."package" AS "source"
                FROM \(Census.Dependency.Record.self) d
                JOIN \(Census.Run.Member.self) m ON m."revision" = d."revision" AND m."run" = \(bind: run.underlying)
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = d."revision" AND o."package" = d."package" AND NOT o."isFixture"
                LEFT JOIN \(Census.Run.Member.self) n
                    ON n."run" = \(bind: run.underlying) AND n."origin" = d."repository" AND n."revision" <> d."revision"
                LEFT JOIN \(Census.Package.Record.self) s ON s."revision" = n."revision" AND NOT s."isNested"
                """,
                as: Row.Dependency.self
            )
        }

        /// The target dependencies of every package of `run`.
        public static func requirements(of run: Census.Run.ID) -> SQL.Expression<Row.Requirement> {
            #sql(
                """
                SELECT e."package" AS "package", e."target" AS "target", e."kind" AS "kind", e."name" AS "name",
                    e."provider" AS "provider", e."traits" AS "traits"
                FROM \(Census.Requirement.Record.self) e
                JOIN \(Census.Run.Member.self) m ON m."revision" = e."revision" AND m."run" = \(bind: run.underlying)
                """,
                as: Row.Requirement.self
            )
        }

        /// The targets of every package of `run`, with their gates and the traits they read.
        public static func targets(of run: Census.Run.ID) -> SQL.Expression<Row.Target> {
            #sql(
                """
                SELECT g."package" AS "package", g."name" AS "name", g."gates" AS "gates", g."reads" AS "reads"
                FROM \(Census.Target.Record.self) g
                JOIN \(Census.Run.Member.self) m ON m."revision" = g."revision" AND m."run" = \(bind: run.underlying)
                """,
                as: Row.Target.self
            )
        }

        /// The library products of every package of `run`.
        public static func products(of run: Census.Run.ID) -> SQL.Expression<Row.Product> {
            #sql(
                """
                SELECT p."package" AS "package", p."name" AS "name", p."targets" AS "targets"
                FROM \(Census.Product.Record.self) p
                JOIN \(Census.Run.Member.self) m ON m."revision" = p."revision" AND m."run" = \(bind: run.underlying)
                WHERE p."kind" = 'library'
                """,
                as: Row.Product.self
            )
        }

        /// The traits of every package of `run`.
        public static func traits(of run: Census.Run.ID) -> SQL.Expression<Row.Trait> {
            #sql(
                """
                SELECT t."package" AS "package", t."name" AS "name", t."enables" AS "enables"
                FROM \(Census.Trait.Record.self) t
                JOIN \(Census.Run.Member.self) m ON m."revision" = t."revision" AND m."run" = \(bind: run.underlying)
                """,
                as: Row.Trait.self
            )
        }

        /// The imports of every package of `run` that re-export a module.
        public static func exports(of run: Census.Run.ID) -> SQL.Expression<Row.Export> {
            #sql(
                """
                SELECT DISTINCT i."package" AS "package", i."target" AS "target", i."module" AS "module"
                FROM \(Census.Import.Record.self) i
                JOIN \(Census.Run.Member.self) m ON m."revision" = i."revision" AND m."run" = \(bind: run.underlying)
                WHERE i."isExported"
                """,
                as: Row.Export.self
            )
        }
    }

    extension Census.Traits {
        /// What the rows of the six statements hold.
        public init(
            dependencies: [Row.Dependency],
            requirements: [Row.Requirement],
            targets: [Row.Target],
            products: [Row.Product],
            traits: [Row.Trait],
            exports: [Row.Export]
        ) {
            func names(_ text: Swift.String) -> [Swift.String] {
                guard let parsed = try? JSON.parse(text), let array = parsed.array else { return [] }
                return array.map { Swift.String($0) }
            }
            self.init(
                dependencies: dependencies.map { row in
                    .init(
                        .init(
                            package: .init(row.package),
                            identity: .init(row.identity),
                            location: "",
                            traits: names(row.traits),
                            conditions: names(row.conditions)
                        ),
                        from: row.source.map { .init($0) }
                    )
                },
                requirements: requirements.compactMap { row in
                    guard let kind = Census.Requirement.Kind(rawValue: row.kind) else { return nil }
                    return .init(
                        package: .init(row.package),
                        target: .init(row.target),
                        kind: kind,
                        name: row.name,
                        provider: row.provider.map { .init($0) },
                        traits: names(row.traits)
                    )
                },
                targets: targets.map { row in
                    .init(package: .init(row.package), name: .init(row.name), path: nil, gates: names(row.gates), reads: names(row.reads))
                },
                products: products.map { row in
                    .init(package: .init(row.package), name: .init(row.name), targets: names(row.targets).map { .init($0) })
                },
                traits: traits.map { .init(package: .init($0.package), name: $0.name, enables: names($0.enables)) },
                exports: exports.map { .init(package: .init($0.package), target: .init($0.target), module: $0.module, isExported: true) }
            )
        }
    }
#endif
