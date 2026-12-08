#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 13: census's inventory holds what a repository's `.github/metadata.yaml` held, which goes. Each
        /// placement gains the family of its README, its platforms, its Embedded target, a fork's upstream and the version
        /// it matches, and how its CI runs. A revision's class is the inventory's, so no revision keeps why a metadata
        /// file could not be read.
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
