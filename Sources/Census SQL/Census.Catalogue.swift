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

        /// The description of every placed library of `run` that has one: a row's `package` is the library's
        /// repository and its `name` the description.
        public static func descriptions(of run: Census.Run.ID) -> Row.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT p."repository" AS "package", r."description" AS "name"
                FROM "placed" p
                JOIN \(Census.Revision.Record.self) r ON r."id" = p."id"
                WHERE r."description" IS NOT NULL
                """,
                as: Row.self
            )
        }
    }
#endif
