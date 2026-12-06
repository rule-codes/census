#if Schema
    import SQL
    import SQL_Macros

    extension Census_Schema {
        /// Version 6: what the trait rules of rule-codes/census#12 read. `targets` keeps the traits that gate every file
        /// of a target and the traits its `#if` conditions name; `packageDependencies` keeps the traits under which a
        /// dependency asks for one of its traits.
        enum Version6 {}
    }

    extension Census_Schema.Version6 {
        static var statements: [SQL.Expression<Void>] {
            [
                #sql(
                    """
                    ALTER TABLE "targets" ADD COLUMN "gates" TEXT NOT NULL DEFAULT '[]'
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "targets" ADD COLUMN "reads" TEXT NOT NULL DEFAULT '[]'
                    """,
                    as: Void.self
                ),
                #sql(
                    """
                    ALTER TABLE "packageDependencies" ADD COLUMN "conditions" TEXT NOT NULL DEFAULT '[]'
                    """,
                    as: Void.self
                ),
            ]
        }
    }
#endif
