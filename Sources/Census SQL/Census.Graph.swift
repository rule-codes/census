#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Graph {
        public static func nodes(of run: Census.Run.ID) -> Census.Node.Statement {
            let libraries = Census.Repository.Class.libraries.map { Swift.String?.some($0.description) }
            return SQL.Expression(
                Census.Revision.Record
                    .join(Census.Run.Member.all) { r, m in m.revision.eq(r.id) && m.run.eq(run.underlying) }
                    .where { r, _ in r.class.in(libraries) }
                    .select { r, _ in Census.Node.Record.Columns(revision: r.id, package: r.repository, class: r.class ?? "") }
            )
        }

        public static func edges(of run: Census.Run.ID) -> Census.Edge.Statement {
            let edges = Census.Rule.Takes
                .where { e in !e.nested }
                .group { e in (e.source, e.target) }
                .select { e in
                    let ungated: some SQL::SQL.Query.Expression<Int> = e.ungated.max() ?? 0
                    return Census.Edge.Record.Columns(source: e.source, target: e.target, ungated: ungated)
                }
            return SQL.Expression(
                SQL::SQL.With {
                    Census.Rule.Takes.statement(in: run)
                } query: {
                    edges
                }
            )
        }

        public static func candidates(of run: Census.Run.ID) -> Census.Candidate.Statement {
            let standard = Census.Repository.Class.standard.rawValue
            let kinds = Census.Rule.Takes
                .join(Census.Revision.Record.all.as(Census.Rule.Holder.self)) { e, k in k.id.eq(e.source) }
            let parents = kinds.join(Census.Revision.Record.all.as(Census.Rule.Held.self)) { e, _, p in p.id.eq(e.target) }
            let kept = parents.where { e, k, p in
                let classed: some SQL::SQL.Query.Expression<Bool> = k.class.neq(standard) && p.concept.neq("")
                return !e.nested && classed
            }
            let owned = kept.where { e, k, p in Census.Rule.declares(e, concept: k.concept, enclosing: p.concept) }
            let unglued = owned.where { e, _, _ in !Census.Rule.glued(e) }
            let rows = unglued.distinct().select { e, _, p in Census.Candidate.Record.Columns(kind: e.source, parent: p.id) }
            return SQL.Expression(
                SQL::SQL.With {
                    Census.Rule.Takes.statement(in: run)
                } query: {
                    rows
                }
            )
        }
    }
#endif
