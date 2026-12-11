#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version22 {}
    }

    extension Census_Schema.Version22 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "coverages" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "platform" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL,
                        "state" TEXT NOT NULL,
                        "lines" INTEGER NOT NULL,
                        "executedLines" INTEGER NOT NULL,
                        "passed" BOOLEAN NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "coveragesKey" ON "coverages" ("repository")"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "coverageFunctions" (
                        "repository" TEXT NOT NULL,
                        "ordinal" INTEGER NOT NULL,
                        "target" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "file" TEXT NOT NULL,
                        "line" INTEGER NOT NULL,
                        "count" INTEGER NOT NULL,
                        "state" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "coverageFunctionsKey" ON "coverageFunctions" ("repository", "ordinal")"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "conformances" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "platform" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL,
                        "state" TEXT NOT NULL,
                        "types" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "conformancesKey" ON "conformances" ("repository")"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "conformanceAnswers" (
                        "repository" TEXT NOT NULL,
                        "ordinal" INTEGER NOT NULL,
                        "target" TEXT NOT NULL,
                        "type" TEXT NOT NULL,
                        "conformance" TEXT NOT NULL,
                        "state" TEXT NOT NULL,
                        "frozen" BOOLEAN NOT NULL,
                        "generic" BOOLEAN NOT NULL,
                        "finding" TEXT NOT NULL,
                        "message" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "conformanceAnswersKey" ON "conformanceAnswers" ("repository", "ordinal")"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "unused" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "platform" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL,
                        "dependents" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "unusedKey" ON "unused" ("repository")"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "unusedSymbols" (
                        "repository" TEXT NOT NULL,
                        "ordinal" INTEGER NOT NULL,
                        "module" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "word" TEXT NOT NULL,
                        "dependents" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "unusedSymbolsKey" ON "unusedSymbols" ("repository", "ordinal")"#, as: Void.self),
            ]
        }
    }
#endif
