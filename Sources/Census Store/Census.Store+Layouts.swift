#if Store
    import Census
    import Census_SQL
    import ISO_9075_Call_Level_Interface
    import SQL
    import SQL_Macros
    import Time

    extension Census.Store {
        struct Tracked {
            let repository: Swift.String
            let head: Swift.String
            let declarations: [Census.Declaration.Record]
        }

        static func track(
            _ tracked: [Tracked],
            at: Time.Instant,
            on connection: borrowing some ISO.`9075`.Connection & ~Copyable & ~Escapable
        ) throws(ISO.`9075`.Error) {
            for revision in tracked {
                try proceed()
                var held: [Swift.String: Census.Declaration.Layout] = [:]
                for row in try Census.Declaration.Layout.where({ $0.repository.eq(revision.repository) }).fetch.all(connection) {
                    held[key(row.package, row.path, row.requirements)] = row
                }
                var kept: [Swift.String: Census.Declaration.Layout] = [:]
                for declaration in revision.declarations {
                    let named = key(declaration.package, declaration.path, declaration.requirements)
                    guard kept[named] == nil else { continue }
                    kept[named] = next(held[named], declaration, repository: revision.repository, head: revision.head, at: at)
                }
                try #sql(
                    """
                    DELETE FROM \(Census.Declaration.Layout.self) WHERE "repository" = \(bind: revision.repository)
                    """,
                    as: Void.self
                )
                .execute(connection)
                try insert(kept.values.sorted { $0.path.utf8.lexicographicallyPrecedes($1.path.utf8) }, on: connection)
            }
        }

        static func key(_ package: Swift.String, _ path: Swift.String, _ requirements: Swift.String) -> Swift.String {
            "\(package)\u{0}\(path)\u{0}\(requirements)"
        }

        static func next(
            _ held: Census.Declaration.Layout?,
            _ declaration: Census.Declaration.Record,
            repository: Swift.String,
            head: Swift.String,
            at: Time.Instant
        ) -> Census.Declaration.Layout {
            func layout(_ layout: Swift.String, frozen: Swift.Bool, heads: Swift.Int, since: Time.Instant) -> Census.Declaration.Layout {
                .init(
                    repository: repository,
                    package: declaration.package,
                    path: declaration.path,
                    requirements: declaration.requirements,
                    layout: layout,
                    isFrozen: frozen,
                    head: head,
                    heads: heads,
                    since: since
                )
            }
            guard let held else { return layout(declaration.layout, frozen: declaration.isFrozen, heads: 1, since: at) }
            if held.layout == declaration.layout {
                let heads = held.head == head ? held.heads : held.heads + 1
                return layout(held.layout, frozen: declaration.isFrozen, heads: heads, since: held.since)
            }
            if held.isFrozen && declaration.isFrozen {
                return layout(held.layout, frozen: true, heads: held.heads, since: held.since)
            }
            return layout(declaration.layout, frozen: declaration.isFrozen, heads: 1, since: at)
        }
    }
#endif
