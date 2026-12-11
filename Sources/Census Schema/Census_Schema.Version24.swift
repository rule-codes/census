#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version24 {}
    }

    extension Census_Schema.Version24 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "sweepPlans" (
                        "run" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "started" TIMESTAMP WITH TIME ZONE NOT NULL,
                        PRIMARY KEY ("run")
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "sweepPlansStarted" ON "sweepPlans" ("started")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "sweepPlanParts" (
                        "run" TEXT NOT NULL,
                        "position" INTEGER NOT NULL,
                        "part" TEXT NOT NULL,
                        PRIMARY KEY ("run", "position")
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "sweepPlanRepositories" (
                        "run" TEXT NOT NULL,
                        "position" INTEGER NOT NULL,
                        "place" INTEGER NOT NULL,
                        "repository" TEXT NOT NULL,
                        PRIMARY KEY ("run", "position", "place")
                    )
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
