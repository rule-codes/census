#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version33 {}
    }

    extension Census_Schema.Version33 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "loosenings" (
                        "repository" TEXT NOT NULL,
                        "commit" TEXT NOT NULL,
                        "file" TEXT NOT NULL,
                        "line" INTEGER NOT NULL,
                        "kind" TEXT NOT NULL,
                        "test" TEXT NOT NULL,
                        "named" BOOLEAN NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "looseningsKey" ON "loosenings" ("repository", "commit", "file", "line", "kind")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "looseningsAt" ON "loosenings" ("at")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
