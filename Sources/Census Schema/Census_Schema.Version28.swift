#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version28 {}
    }

    extension Census_Schema.Version28 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "placements" ADD COLUMN "platform" BOOLEAN NOT NULL DEFAULT FALSE"#, as: Void.self)
            ]
        }
    }
#endif
