#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version13 {}
    }

    extension Census_Schema.Version13 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "readme" TEXT"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "platforms" TEXT"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "embeddedTarget" TEXT"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "upstream" TEXT"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "matches" TEXT"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "ci" TEXT"#, as: Void.self),
                #sql(#"ALTER TABLE "repositoryRevisions" DROP COLUMN "unread""#, as: Void.self),
            ]
        }
    }
#endif
