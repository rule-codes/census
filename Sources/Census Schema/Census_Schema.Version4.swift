#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 4: every sweep (census#9). `sweeps` keeps one row per sweep for good, numbered as recorded;
        /// `sweepJobs` its jobs and parts with their times, 90 days; `results` every result of a sweep per
        /// repository, 14 days, by the sweep's number; `resultDays` one summary per repository, kind and day, 90
        /// days. `lint` is made again with whether the tool measured the repository and its notes, and filled from
        /// its version 3 rows, which were all measured. `lintRules` keeps the count of each rule and severity of the
        /// latest lint of each repository and tool (census#7), and `lintTotals` the fleet's totals after each sweep
        /// that linted, for good.
        enum Version4 {}
    }

    extension Census_Schema.Version4 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "sweeps" (
                        "id" INTEGER NOT NULL,
                        "kind" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "started" TIMESTAMP WITH TIME ZONE,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL,
                        "partial" BOOLEAN NOT NULL,
                        "rule" TEXT NOT NULL,
                        "swift" TEXT NOT NULL,
                        "image" TEXT NOT NULL,
                        "results" INTEGER NOT NULL,
                        "green" INTEGER NOT NULL,
                        "red" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "sweepsID" ON "sweeps" ("id")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "sweepsRun" ON "sweeps" ("run")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "sweepsKind" ON "sweeps" ("kind", "at")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "sweepJobs" (
                        "sweep" INTEGER NOT NULL,
                        "name" TEXT NOT NULL,
                        "part" TEXT,
                        "tested" INTEGER,
                        "members" INTEGER,
                        "files" INTEGER,
                        "buildSeconds" INTEGER,
                        "testSeconds" INTEGER,
                        "rounds" INTEGER,
                        "seconds" INTEGER,
                        "queued" TIMESTAMP WITH TIME ZONE,
                        "started" TIMESTAMP WITH TIME ZONE,
                        "completed" TIMESTAMP WITH TIME ZONE,
                        "conclusion" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "sweepJobsSweep" ON "sweepJobs" ("sweep")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "results" (
                        "sweep" INTEGER NOT NULL,
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "state" TEXT NOT NULL,
                        "reason" TEXT NOT NULL,
                        "detail" TEXT NOT NULL,
                        "tests" INTEGER,
                        "testSeconds" INTEGER,
                        "seconds" INTEGER
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "resultsKey" ON "results" ("repository", "sweep")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "resultsSweep" ON "results" ("sweep")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "resultDays" (
                        "repository" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "day" INTEGER NOT NULL,
                        "sweeps" INTEGER NOT NULL,
                        "green" INTEGER NOT NULL,
                        "red" INTEGER NOT NULL,
                        "medianTestSeconds" INTEGER,
                        "longestTestSeconds" INTEGER
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "resultDaysKey" ON "resultDays" ("repository", "kind", "day")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "resultDaysDay" ON "resultDays" ("kind", "day")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "lint" RENAME TO "lintVersion3"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP INDEX "lintKey"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP INDEX "lintLatest"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "lint" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "tool" TEXT NOT NULL,
                        "measured" BOOLEAN NOT NULL,
                        "findings" INTEGER NOT NULL,
                        "notes" INTEGER NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    INSERT INTO "lint" ("repository", "head", "tool", "measured", "findings", "notes", "run", "at")
                    SELECT l."repository", l."head", l."tool", TRUE, l."findings", 0, l."run", l."at" FROM "lintVersion3" l
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "lintVersion3"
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
                #sql(
                    """
                    CREATE TABLE "lintRules" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "tool" TEXT NOT NULL,
                        "rule" TEXT NOT NULL,
                        "severity" TEXT NOT NULL,
                        "findings" INTEGER NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "lintRulesKey" ON "lintRules" ("repository", "tool", "rule", "severity")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "lintRulesRule" ON "lintRules" ("rule")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "lintTotals" (
                        "sweep" INTEGER NOT NULL,
                        "tool" TEXT NOT NULL,
                        "rule" TEXT NOT NULL,
                        "severity" TEXT NOT NULL,
                        "findings" INTEGER NOT NULL,
                        "repositories" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "lintTotalsSweep" ON "lintTotals" ("sweep")
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
