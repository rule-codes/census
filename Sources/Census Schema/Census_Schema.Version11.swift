#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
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
