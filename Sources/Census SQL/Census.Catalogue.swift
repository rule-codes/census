#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Catalogue {
        /// Every library product that the root package of a placed library of `run` vends.
        public static func products(of run: Census.Run.ID) -> Row.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT o."package" AS "package", o."name" AS "name"
                FROM "placed" p
                JOIN \(Census.Product.Record.self) o ON o."revision" = p."id" AND o."package" = p."repository"
                WHERE o."kind" = 'library'
                """,
                as: Row.self
            )
        }
    }
#endif
