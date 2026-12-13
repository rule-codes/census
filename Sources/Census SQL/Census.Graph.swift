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
            #sql(
                """
                WITH \(Census.Rule.placed(in: run)), \(Census.Rule.takes)
                SELECT e."source" AS "source", e."target" AS "target", MAX(e."ungated") AS "ungated"
                FROM "takes" e
                WHERE NOT e."nested"
                GROUP BY e."source", e."target"
                """,
                as: Census.Edge.Record.self
            )
        }

        public static func candidates(of run: Census.Run.ID) -> Census.Candidate.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run)), \(Census.Rule.takes), \(Census.Rule.own), \(Census.Rule.glue)
                SELECT DISTINCT e."source" AS "kind", p."id" AS "parent"
                FROM "takes" e
                JOIN "placed" k ON k."id" = e."source"
                JOIN "placed" p ON p."id" = e."target"
                JOIN "own" y
                    ON y."revision" = e."source" AND y."package" = e."package" AND y."concept" = k."concept"
                    AND y."enclosing" = p."concept"
                WHERE NOT e."nested" AND k."class" <> \(bind: Census.Repository.Class.standard.rawValue) AND p."concept" <> ''
                    AND NOT EXISTS (SELECT 1 FROM "glue" u WHERE u."revision" = e."source" AND u."package" = e."package")
                """,
                as: Census.Candidate.Record.self
            )
        }
    }
#endif
