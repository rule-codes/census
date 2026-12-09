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

        /// The description of every placed library of `run` that has one, preferring its placement's description over
        /// its revision's: a row's `package` is the library's repository and its `name` the description.
        public static func descriptions(of run: Census.Run.ID) -> Row.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT p."repository" AS "package", COALESCE(pl."description", r."description") AS "name"
                FROM "placed" p
                JOIN \(Census.Revision.Record.self) r ON r."id" = p."id"
                LEFT JOIN \(Census.Placement.Record.self) pl
                    ON pl."owner" || '/' || LOWER(pl."name") = LOWER(p."repository")
                WHERE COALESCE(pl."description", r."description") IS NOT NULL
                """,
                as: Row.self
            )
        }

        /// The platforms stated on the placement of every placed library of `run` that restricts them: a row's
        /// `package` is the library's repository and its `name` the comma-separated platforms.
        public static func platforms(of run: Census.Run.ID) -> Row.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT p."repository" AS "package", pl."platforms" AS "name"
                FROM "placed" p
                JOIN \(Census.Placement.Record.self) pl
                    ON pl."owner" || '/' || LOWER(pl."name") = LOWER(p."repository")
                WHERE pl."platforms" IS NOT NULL
                """,
                as: Row.self
            )
        }

        /// The Embedded target stated on the placement of every placed library of `run` that names one: a row's
        /// `package` is the library's repository and its `name` the target.
        public static func embedded(of run: Census.Run.ID) -> Row.Statement {
            #sql(
                """
                WITH \(Census.Rule.placed(in: run))
                SELECT p."repository" AS "package", pl."embeddedTarget" AS "name"
                FROM "placed" p
                JOIN \(Census.Placement.Record.self) pl
                    ON pl."owner" || '/' || LOWER(pl."name") = LOWER(p."repository")
                WHERE pl."embeddedTarget" IS NOT NULL
                """,
                as: Row.self
            )
        }
    }
#endif
