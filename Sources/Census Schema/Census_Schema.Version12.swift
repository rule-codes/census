#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version12 {}
    }

    extension Census_Schema.Version12 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    UPDATE "repositoryRevisions" SET "class" = NULL WHERE "class" = 'library'
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    UPDATE "repositoryRevisions" SET "class" = CASE "layer"
                        WHEN 'atoms' THEN 'atom'
                        WHEN 'molecules' THEN 'atom'
                        WHEN 'standards' THEN 'standard'
                        WHEN 'compositions' THEN 'composition'
                        WHEN 'control' THEN 'control'
                    END
                    WHERE "class" IS NULL AND "layer" IS NOT NULL
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "repositoryRevisions" DROP COLUMN "layer"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "repositoryRevisions" DROP COLUMN "destination"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    UPDATE "placements" SET "class" = NULL WHERE "class" = 'library'
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "placements" DROP COLUMN "destination"
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    DROP TABLE "governed"
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
