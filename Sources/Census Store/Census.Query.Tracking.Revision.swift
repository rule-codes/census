#if Store
    import Census
    import Census_SQL
    import Census_Rules

    extension Census.Query.Tracking {
        struct Revision: Sendable {
            let repository: Swift.String
            let head: Swift.String
            let declarations: [Census.Declaration.Record]

            init(repository: Swift.String, head: Swift.String, declarations: [Census.Declaration.Record]) {
                self.repository = repository
                self.head = head
                self.declarations = declarations
            }
        }
    }
#endif
