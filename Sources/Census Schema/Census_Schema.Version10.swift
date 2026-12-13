#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version10 {}
    }

    extension Census_Schema.Version10 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "hopCounts" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "functions" INTEGER NOT NULL,
                        "switches" INTEGER NOT NULL,
                        "spawns" INTEGER NOT NULL,
                        "unknown" INTEGER NOT NULL,
                        "neither" INTEGER NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "hopCountsRepository" ON "hopCounts" ("repository")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
