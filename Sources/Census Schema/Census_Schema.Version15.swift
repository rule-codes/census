#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 15: indexes `runMembers` by `(run, origin)` for dependency lookups, and stores each run's derived
        /// catalogue and rule findings so catalogue, entry, worklist and status pages read indexed rows without
        /// recomputing the fleet graph or holding in-memory caches.
        enum Version15 {}
    }

    extension Census_Schema.Version15 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE INDEX "runMembersOrigin" ON "runMembers" ("run", "origin")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "runDerived" (
                        "run" INTEGER PRIMARY KEY REFERENCES "runs"("id") ON DELETE CASCADE
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "runCatalogue" (
                        "run" INTEGER NOT NULL REFERENCES "runs"("id") ON DELETE CASCADE,
                        "repository" TEXT NOT NULL,
                        "class" TEXT NOT NULL,
                        "depth" INTEGER NOT NULL,
                        "description" TEXT,
                        "platforms" TEXT NOT NULL,
                        "embeddedTarget" TEXT,
                        "products" TEXT NOT NULL,
                        "takes" TEXT NOT NULL,
                        "taken" TEXT NOT NULL,
                        PRIMARY KEY ("run", "repository")
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "runFindings" (
                        "run" INTEGER NOT NULL REFERENCES "runs"("id") ON DELETE CASCADE,
                        "rule" TEXT NOT NULL,
                        "package" TEXT NOT NULL,
                        "detail" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "runFindingsRun" ON "runFindings" ("run")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
