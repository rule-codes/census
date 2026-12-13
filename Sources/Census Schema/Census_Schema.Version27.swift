#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version27 {}
    }

    extension Census_Schema.Version27 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "organization" TEXT"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "tests" INTEGER"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "passing" INTEGER"#, as: Void.self),
                #sql(#"ALTER TABLE "placements" ADD COLUMN "differences" TEXT"#, as: Void.self),
            ]
        }
    }
#endif
