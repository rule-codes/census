#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 11: where each repository is held, `placements`: its owner, lowercased, and name, whether it is
        /// public, whether it is archived, and the class it states. One row per repository, unique by owner and name; a
        /// listing replaces the rows of each owner it names. It names no revision or run: pruning leaves it.
        enum Version11 {}
    }

    extension Census_Schema.Version11 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "placements" (
                        "owner" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "visibility" TEXT NOT NULL,
                        "archived" BOOLEAN NOT NULL,
                        "class" TEXT,
                        "destination" TEXT,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "placementsKey" ON "placements" ("owner", "name")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
