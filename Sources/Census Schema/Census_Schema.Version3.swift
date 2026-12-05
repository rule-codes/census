#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 3: what the sweeps found, `checks` and `lint`. Each row is one repository at one head on one kind of
        /// build, or for one lint tool, unique by that key, so a record sent twice writes nothing new. A repository is
        /// stored lowercased. A check's `since` is when its present state began. Neither table names a revision or a
        /// run: pruning the runs leaves them. The index on the key's repository and kind (or tool) with `at` finds the
        /// latest row of each repository.
        enum Version3 {}
    }

    extension Census_Schema.Version3 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "checks" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "state" TEXT NOT NULL,
                        "since" TIMESTAMP WITH TIME ZONE NOT NULL,
                        "detail" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "checksKey" ON "checks" ("repository", "head", "kind")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "checksLatest" ON "checks" ("repository", "kind", "at")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "lint" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "tool" TEXT NOT NULL,
                        "findings" INTEGER NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "lintKey" ON "lint" ("repository", "head", "tool")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "lintLatest" ON "lint" ("repository", "tool", "at")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
