#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 8: the allocation counts of the gate `allocations`. `allocationCounts` keeps each public call of the
        /// latest count of each repository, and `allocationUncounted` each declaration that count did not count, with
        /// its reason.
        enum Version8 {}
    }

    extension Census_Schema.Version8 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "allocationCounts" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "call" TEXT NOT NULL,
                        "count" INTEGER NOT NULL,
                        "expected" INTEGER NOT NULL,
                        "held" BOOLEAN NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "allocationCountsRepository" ON "allocationCounts" ("repository")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "allocationUncounted" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "declaration" TEXT NOT NULL,
                        "reason" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "allocationUncountedRepository" ON "allocationUncounted" ("repository")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
