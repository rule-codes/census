#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        enum Version16 {}
    }

    extension Census_Schema.Version16 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(#"ALTER TABLE "declarations" ADD COLUMN "shape" TEXT NOT NULL DEFAULT ''"#, as: Void.self),
                #sql(#"CREATE INDEX "declarationsShape" ON "declarations" ("shape", "kind")"#, as: Void.self),
            ]
        }
    }
#endif
