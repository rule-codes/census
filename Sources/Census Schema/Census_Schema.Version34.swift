#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version34 {}
    }

    extension Census_Schema.Version34 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "layer" TEXT"#, as: Void.self),
                #sql(
                    """
                    UPDATE "placements" SET "layer" = CASE "name"
                        WHEN 'iso-9945' THEN 'standard'
                        WHEN 'posix' THEN 'retry'
                        WHEN 'apple-darwin' THEN 'system'
                        WHEN 'linux' THEN 'system'
                        WHEN 'linux-kernel' THEN 'system'
                        WHEN 'microsoft-windows-32' THEN 'system'
                        WHEN 'darwin' THEN 'joined'
                        WHEN 'windows' THEN 'joined'
                        WHEN 'kernel' THEN 'kernel'
                    END
                    WHERE "owner" = 'rule-codes'
                    """,
                    as: Void.self
                ),
                #sql(#"ALTER TABLE "placements" DROP COLUMN "platform""#, as: Void.self),
            ]
        }
    }
#endif
