#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 12: the fleet has no layers. A revision keeps the class it states and no layer: one that stated a
        /// layer and no class keeps the class that layer maps to, and the word `library`, which said "of the
        /// organization's layer", is no class. `destination` and the organizations a revision governs, which placed a
        /// library by an organization's layer, are dropped.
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
