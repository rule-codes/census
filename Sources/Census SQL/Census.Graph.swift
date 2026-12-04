#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Graph {
        /// Every placed library of `run`, with its root package's path, which is its repository's, and its layer.
        public static func nodes(of run: Census.Run.ID) -> Census.Node.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT p."id" AS "revision", p."repository" AS "package", p."layer" AS "layer" FROM "placed" p
                """,
                as: Census.Node.Record.self
            )
        }

        /// Every edge of `run` between root packages that no trait gates, each once.
        public static func edges(of run: Census.Run.ID) -> Census.Edge.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run)), \(Census.Rule.takes)
                SELECT DISTINCT e."source" AS "source", e."target" AS "target"
                FROM "takes" e
                WHERE NOT e."nested" AND e."ungated" = 1
                """,
                as: Census.Edge.Record.self
            )
        }

        /// Every kind of `run` with its parent, each once: a library outside the standards layer that is no glue package,
        /// whose root package declares a public type, typealias or macro whose concept is the one its name claims, and
        /// that takes, gated or not, the library whose name claims the concept of the path around that declaration. In
        /// the standards layer a package is a specification, 1:1 with its document, and never a kind of its authority.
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
                WHERE NOT e."nested" AND k."layer" <> \(bind: Census.Layer.standards.rawValue) AND p."concept" <> ''
                    AND NOT EXISTS (SELECT 1 FROM "glue" u WHERE u."revision" = e."source" AND u."package" = e."package")
                """,
                as: Census.Candidate.Record.self
            )
        }
    }
#endif
