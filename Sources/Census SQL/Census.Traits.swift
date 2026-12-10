#if SQL
    public import Census
    import JSON
    import Package
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Traits {
        public static func dependencies(of run: Census.Run.ID) -> SQL.Expression<Row.Dependency> {
            let built = Census.Repository.Class.downstream
                .map { stated -> ISO.`9075`.Fragment in "\(bind: stated.description)" }
                .joined(separator: ", ")
            return #sql(
                """
                SELECT d."package" AS "package", d."identity" AS "identity", d."traits" AS "traits",
                    d."conditions" AS "conditions", s."package" AS "source", d."location" AS "location",
                    (r."class" IS NOT NULL AND r."class" IN (\(built))) AS "built"
                FROM \(Census.Dependency.Record.self) d
                JOIN \(Census.Run.Member.self) m ON m."revision" = d."revision" AND m."run" = \(bind: run.underlying)
                JOIN \(Census.Revision.Record.self) r ON r."id" = d."revision"
                JOIN \(Census.Package.Record.self) o
                    ON o."revision" = d."revision" AND o."package" = d."package" AND NOT o."isFixture"
                LEFT JOIN \(Census.Run.Member.self) n
                    ON n."run" = \(bind: run.underlying) AND n."origin" = d."repository" AND n."revision" <> d."revision"
                LEFT JOIN \(Census.Package.Record.self) s ON s."revision" = n."revision" AND NOT s."isNested"
                """,
                as: Row.Dependency.self
            )
        }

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
        public init(
            dependencies: [Row.Dependency],
            requirements: [Row.Requirement],
            targets: [Row.Target],
            products: [Row.Product],
            traits: [Row.Trait],
            exports: [Row.Export]
        ) {
            func names(_ text: Swift.String) -> [Swift.String] {
                do {
                    return try JSON.parse(text).array?.map { Swift.String($0) } ?? []
                } catch {
                    return []
                }
            }
            let declaring = Swift.Set(dependencies.map(\.package))
            func within(_ row: Row.Dependency) -> Census.Package.ID? {
                guard row.source == nil else { return nil }
                return declaring.filter { $0 != row.package && row.location.hasSuffix("/" + $0) }
                    .max { $0.utf8.count < $1.utf8.count }
                    .map { .init($0) }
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
                        from: row.source.map { .init($0) },
                        within: within(row),
                        isBuilt: row.built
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
