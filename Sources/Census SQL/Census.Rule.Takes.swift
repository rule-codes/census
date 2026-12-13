#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Rule {
        @Table("takes")
        public struct Takes: SQL::SQL.Table, Equatable, Sendable {
            public let source: Int
            public let package: String
            public let identity: String
            public let target: Int
            public let into: String
            public let nested: Bool
            public let ungated: Int
        }
    }

    extension Census.Rule.Takes {
        public static func statement(in run: Census.Run.ID) -> some SQL::SQL.Query.Partial<Self> {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let product = Census.Requirement.Kind.product.rawValue
            let targeted = Census.Requirement.Record
                .join(Census.Target.Record.all) { e, g in
                    let same: some SQL::SQL.Query.Expression<Bool> = g.revision.eq(e.revision) && g.package.eq(e.package)
                    return same && g.name.eq(e.target)
                }
            let depended = targeted.join(Census.Dependency.Record.all) { e, _, d in
                let same: some SQL::SQL.Query.Expression<Bool> = d.revision.eq(e.revision) && d.package.eq(e.package)
                return same && e.provider.lower().eq(d.identity)
            }
            let placed = depended.join(Census.Revision.Record.all) { _, _, d, r in r.id.eq(d.revision) && r.class.in(libraries) }
            let members = placed.where { _, _, _, r in r.id.in(Census.Run.Member.revisions(in: run)) }
            let packaged = members.join(Census.Package.Record.all) { _, _, d, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(d.revision) && o.package.eq(d.package)
                return same && !o.isFixture
            }
            let origins = packaged.join(Census.Run.Member.all.as(Census.Rule.Origin.self)) { _, _, d, _, _, n in
                n.run.eq(run.underlying) && n.origin.eq(d.repository)
            }
            let taken = origins.join(Census.Revision.Record.all.as(Census.Rule.Held.self)) { _, _, d, _, _, n, t in
                let same: some SQL::SQL.Query.Expression<Bool> = t.id.eq(n.revision) && t.class.in(libraries)
                return same && t.id.neq(d.revision)
            }
            let products = taken.where { e, g, _, _, _, _, _ in e.kind.eq(product) && Census.Target.Record.regular(g) }
            let grouped = products.group { _, _, d, _, o, _, t in (d.revision, d.package, d.identity, t.id, t.repository, o.isNested) }
            return grouped.select { e, _, d, _, o, _, t in
                let open: some SQL::SQL.Query.Expression<Int> = SQL::SQL.Case<Bool, Int>().when(e.traits.eq("[]"), then: 1).else(0)
                let ungated: some SQL::SQL.Query.Expression<Int> = open.max() ?? 0
                return Self.Columns(
                    source: d.revision,
                    package: d.package,
                    identity: d.identity,
                    target: t.id,
                    into: t.repository,
                    nested: o.isNested,
                    ungated: ungated
                )
            }
        }
    }
#endif
