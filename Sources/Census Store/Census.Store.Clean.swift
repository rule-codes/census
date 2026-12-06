#if Store
    import Cardinal
    import Census
    import Census_SQL
    import Census_Schema
    import Git
    import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import SQL_Migrations
    import Tagged
    import Time

    extension Census.Store {

        /// A clean revision of a repository read, as ``ingest(_:into:on:)`` looks it up.
        @Selection
        struct Clean {
            let id: Int
            let repository: Swift.String
            let head: Swift.String
            let reader: Int
        }
    }
#endif
