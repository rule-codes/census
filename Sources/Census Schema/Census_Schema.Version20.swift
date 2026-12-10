#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version20 {}
    }

    extension Census_Schema.Version20 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    CREATE TABLE "interfaces" (
                        "repository" TEXT NOT NULL,
                        "head" TEXT NOT NULL,
                        "platform" TEXT NOT NULL,
                        "run" TEXT NOT NULL,
                        "at" TIMESTAMP WITH TIME ZONE NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "interfacesKey" ON "interfaces" ("repository")"#, as: Void.self),
                #sql(
                    """
                    CREATE TABLE "interfaceSymbols" (
                        "repository" TEXT NOT NULL,
                        "ordinal" INTEGER NOT NULL,
                        "module" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "declaration" TEXT NOT NULL,
                        "conformances" TEXT NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(#"CREATE UNIQUE INDEX "interfaceSymbolsKey" ON "interfaceSymbols" ("repository", "ordinal")"#, as: Void.self),
            ]
        }
    }
#endif
