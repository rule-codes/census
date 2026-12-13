#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Catalogue {
        public static func products(of run: Census.Run.ID) -> Row.Statement {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            return SQL.Expression(
                Census.Revision.Record
                    .join(Census.Run.Member.all) { p, m in m.revision.eq(p.id) && m.run.eq(run.underlying) }
                    .join(Census.Product.Record.all) { p, _, o in o.revision.eq(p.id) && o.package.eq(p.repository) }
                    .where { p, _, o in p.class.in(libraries) && o.kind.eq("library") }
                    .select { _, _, o in Row.Columns(package: o.package, name: o.name) }
            )
        }

        public static func descriptions(of run: Census.Run.ID) -> Row.Statement {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            let members = Census.Revision.Record
                .join(Census.Run.Member.all) { p, m in m.revision.eq(p.id) && m.run.eq(run.underlying) }
                .where { p, _ in p.class.in(libraries) }
            let placed = members.join(left: Census.Placement.Record.all) { p, _, pl in
                let slug: some SQL::SQL.Query.Expression<Swift.String> = pl.owner + "/" + pl.name.lower()
                return slug.eq(p.repository.lower())
            }
            let described = placed.where { p, _, pl in
                let stated: some SQL::SQL.Query.Expression<Bool> = pl.description.isNot(nil)
                let revised: some SQL::SQL.Query.Expression<Bool> = p.description.isNot(nil)
                return stated || revised
            }
            let rows = described.select { p, _, pl in
                let stated: SQL::SQL.Query.Coalesce<Swift.String?> = pl.description ?? p.description
                let named: SQL::SQL.Query.Coalesce<Swift.String> = stated ?? ""
                return Row.Columns(package: p.repository, name: named)
            }
            return SQL.Expression(rows)
        }

        public static func platforms(of run: Census.Run.ID) -> Row.Statement {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            return SQL.Expression(
                Census.Revision.Record
                    .join(Census.Run.Member.all) { p, m in m.revision.eq(p.id) && m.run.eq(run.underlying) }
                    .join(Census.Placement.Record.all) { p, _, pl in
                        let slug: some SQL::SQL.Query.Expression<Swift.String> = pl.owner + "/" + pl.name.lower()
                        return slug.eq(p.repository.lower())
                    }
                    .where { p, _, pl in p.class.in(libraries) && pl.platforms.isNot(nil) }
                    .select { p, _, pl in Row.Columns(package: p.repository, name: pl.platforms ?? "") }
            )
        }

        public static func embedded(of run: Census.Run.ID) -> Row.Statement {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            return SQL.Expression(
                Census.Revision.Record
                    .join(Census.Run.Member.all) { p, m in m.revision.eq(p.id) && m.run.eq(run.underlying) }
                    .join(Census.Placement.Record.all) { p, _, pl in
                        let slug: some SQL::SQL.Query.Expression<Swift.String> = pl.owner + "/" + pl.name.lower()
                        return slug.eq(p.repository.lower())
                    }
                    .where { p, _, pl in p.class.in(libraries) && pl.embeddedTarget.isNot(nil) }
                    .select { p, _, pl in Row.Columns(package: p.repository, name: pl.embeddedTarget ?? "") }
            )
        }
    }
#endif
