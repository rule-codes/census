#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 2: only what a rule reads. The tables no rule, page or command reads go (`typeReferences`,
        /// `memberUses`, `extensions`), and so does `products.concept`. `members` becomes a count on its target, of the
        /// public members the glue rule asks for, and `declarations` keeps a revision's public declarations with the
        /// columns the rules join on. `targets` and `declarations` are made again and filled from their version 1 rows,
        /// because an added `NOT NULL` column is written differently on SQLite and PostgreSQL.
        enum Version2 {}
    }

    extension Census_Schema.Version2 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    ALTER TABLE "targets" RENAME TO "targetsVersion1"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "targets" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "name" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "path" TEXT,
                        "files" INTEGER NOT NULL,
                        "lines" INTEGER NOT NULL,
                        "concept" TEXT NOT NULL,
                        "exposed" BOOLEAN NOT NULL,
                        "members" INTEGER NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    INSERT INTO "targets"
                        ("revision", "package", "name", "kind", "path", "files", "lines", "concept", "exposed", "members")
                    SELECT t."revision", t."package", t."name", t."kind", t."path", t."files", t."lines", t."concept",
                        t."exposed",
                        (
                            SELECT COUNT(*) FROM "members" m
                            WHERE m."revision" = t."revision" AND m."package" = t."package" AND m."target" = t."name"
                                AND m."access" = 'public'
                        )
                    FROM "targetsVersion1" t
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "targetsVersion1"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE UNIQUE INDEX "targetsKey" ON "targets" ("revision", "package", "name")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "declarations" RENAME TO "declarationsVersion1"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE TABLE "declarations" (
                        "revision" INTEGER NOT NULL REFERENCES "repositoryRevisions"("id") ON DELETE CASCADE,
                        "package" TEXT NOT NULL,
                        "target" TEXT NOT NULL,
                        "path" TEXT NOT NULL,
                        "kind" TEXT NOT NULL,
                        "cases" INTEGER,
                        "requirements" TEXT NOT NULL,
                        "concept" TEXT NOT NULL,
                        "enclosing" TEXT NOT NULL,
                        "claimed" BOOLEAN NOT NULL
                    )
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    INSERT INTO "declarations"
                        ("revision", "package", "target", "path", "kind", "cases", "requirements", "concept", "enclosing",
                        "claimed")
                    SELECT "revision", "package", "target", "path", "kind", "cases", "requirements", "concept", "enclosing",
                        "claimed"
                    FROM "declarationsVersion1"
                    WHERE "access" = 'public'
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "declarationsVersion1"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    CREATE INDEX "declarationsTarget" ON "declarations" ("revision", "package", "target")
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "members"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "memberUses"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "typeReferences"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "extensions"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "products" DROP COLUMN "concept"
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
