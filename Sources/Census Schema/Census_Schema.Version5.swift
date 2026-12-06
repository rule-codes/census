#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 5: the harness of rule-codes/rule#41. `harnessResults` keeps the latest result of each repository and
        /// tool: whether the tool's change was kept, why, and the findings before and after it.
        enum Version5 {}
    }

    extension Census_Schema.Version5 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "harnessResults" (
                        "repository" TEXT NOT NULL,
                        "tool" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "verdict" TEXT NOT NULL,
                        "reason" TEXT NOT NULL,
                        "before" INTEGER NOT NULL,
                        "after" INTEGER NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "harnessResultsKey" ON "harnessResults" ("repository", "tool")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
