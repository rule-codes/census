#if SQL
    public import Census
    import JSON
    import Package
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Traits {
        public static func dependencies(of run: Census.Run.ID) -> some SQL::SQL.Statement<Row.Dependency> {
            let built = Census.Repository.Class.downstream.map { Swift.String?.some($0.description) }
            let run = run.underlying
            let members = Census.Dependency.Record
                .join(Census.Run.Member.all) { d, m in m.revision.eq(d.revision) && m.run.eq(run) }
            let revised = members.join(Census.Revision.Record.all) { d, _, r in r.id.eq(d.revision) }
            let packaged = revised.join(Census.Package.Record.all) { d, _, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(d.revision) && o.package.eq(d.package)
                return same && !o.isFixture
            }
            let provided = packaged.join(left: Census.Run.Member.all.as(Provider.self)) { d, _, _, _, n in
                let same: some SQL::SQL.Query.Expression<Bool> = n.run.eq(run) && n.origin.eq(d.repository)
                return same && n.revision.neq(d.revision)
            }
            let sourced = provided.join(left: Census.Package.Record.all.as(Provided.self)) { _, _, _, _, n, s in
                let same: some SQL::SQL.Query.Expression<Bool> = n.revision.eq(s.revision)
                return same && !s.isNested
            }
            return sourced.select { d, _, r, _, _, s in
                let isClassed: some SQL::SQL.Query.Expression<Bool> = r.class.isNot(nil)
                let isListed: some SQL::SQL.Query.Expression<Bool> = r.class.in(built)
                let isBuilt: some SQL::SQL.Query.Expression<Bool> = isClassed && isListed
                return Row.Dependency.Columns(
                    package: d.package,
                    identity: d.identity,
                    traits: d.traits,
                    conditions: d.conditions,
                    source: s.package,
                    location: d.location,
                    built: isBuilt
                )
            }
        }

        public static func requirements(of run: Census.Run.ID) -> some SQL::SQL.Statement<Row.Requirement> {
            Census.Requirement.Record
                .join(Census.Run.Member.all) { e, m in m.revision.eq(e.revision) && m.run.eq(run.underlying) }
                .select { e, _ in
                    Row.Requirement.Columns(
                        package: e.package,
                        target: e.target,
                        kind: e.kind,
                        name: e.name,
                        provider: e.provider,
                        traits: e.traits
                    )
                }
        }

        public static func targets(of run: Census.Run.ID) -> some SQL::SQL.Statement<Row.Target> {
            Census.Target.Record
                .join(Census.Run.Member.all) { g, m in m.revision.eq(g.revision) && m.run.eq(run.underlying) }
                .select { g, _ in Row.Target.Columns(package: g.package, name: g.name, gates: g.gates, reads: g.reads) }
        }

        public static func products(of run: Census.Run.ID) -> some SQL::SQL.Statement<Row.Product> {
            Census.Product.Record
                .join(Census.Run.Member.all) { p, m in m.revision.eq(p.revision) && m.run.eq(run.underlying) }
                .where { p, _ in p.kind.eq("library") }
                .select { p, _ in Row.Product.Columns(package: p.package, name: p.name, targets: p.targets) }
        }

        public static func traits(of run: Census.Run.ID) -> some SQL::SQL.Statement<Row.Trait> {
            Census.Trait.Record
                .join(Census.Run.Member.all) { t, m in m.revision.eq(t.revision) && m.run.eq(run.underlying) }
                .select { t, _ in Row.Trait.Columns(package: t.package, name: t.name, enables: t.enables) }
        }

        public static func exports(of run: Census.Run.ID) -> some SQL::SQL.Statement<Row.Export> {
            Census.Import.Record
                .join(Census.Run.Member.all) { i, m in m.revision.eq(i.revision) && m.run.eq(run.underlying) }
                .where { i, _ in i.isExported }
                .distinct()
                .select { i, _ in Row.Export.Columns(package: i.package, target: i.target, module: i.module) }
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
