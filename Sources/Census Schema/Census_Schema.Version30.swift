#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version30 {}
    }

    extension Census_Schema.Version30 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "hiddenCounts" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "functions" INTEGER NOT NULL,
                        "hidden" INTEGER NOT NULL,
                        "unknown" INTEGER NOT NULL,
                        "clean" INTEGER NOT NULL,
                        "taskLocal" INTEGER NOT NULL,
                        "global" INTEGER NOT NULL,
                        "clock" INTEGER NOT NULL,
                        "random" INTEGER NOT NULL,
                        "environment" INTEGER NOT NULL,
                        "files" INTEGER NOT NULL,
                        "network" INTEGER NOT NULL,
                        "processes" INTEGER NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "hiddenCountsRepository" ON "hiddenCounts" ("repository")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "hiddenEntries" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "function" TEXT NOT NULL,
                        "sources" TEXT NOT NULL,
                        "lines" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "hiddenEntriesRepository" ON "hiddenEntries" ("repository")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
