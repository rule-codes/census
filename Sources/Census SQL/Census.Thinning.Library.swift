#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Thinning {
        @Selection
        public struct Library: Equatable, Sendable {
            public let package: String
            public let module: String
        }
    }

    extension Census.Thinning.Library {
        public static func statement(of run: Census.Run.ID) -> some SQL::SQL.Statement<Self> {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let revised = Census.Target.Record
                .join(Census.Revision.Record.all) { g, r in r.id.eq(g.revision) && r.class.in(libraries) }
            let members = revised.join(Census.Run.Member.all) { _, r, m in m.revision.eq(r.id) && m.run.eq(run.underlying) }
            let packaged = members.join(Census.Package.Record.all) { g, _, _, o in
                let same: some SQL::SQL.Query.Expression<Bool> = o.revision.eq(g.revision) && o.package.eq(g.package)
                let rooted: some SQL::SQL.Query.Expression<Bool> = !o.isNested && !o.isFixture
                return same && rooted
            }
            let shipped = packaged.where { g, _, _, _ in Census.Target.Record.shipped(g) }
            return shipped.distinct().select { g, r, _, _ in
                let module: some SQL::SQL.Query.Expression<Swift.String> = g.name.replace(" ", "_")
                return Self.Columns(package: r.repository, module: module)
            }
        }
    }
#endif
