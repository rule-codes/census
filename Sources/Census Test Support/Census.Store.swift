#if Store && Rules
    public import Census
    public import Census_Store
    import GitHub
    public import ISO_9075_Call_Level_Interface
    import Time

    extension Census.Store {
        public func state(classes: [(Swift.String, Census.Repository.Class)]) async throws(ISO.`9075`.Error) {
            try await Self.state(self, classes: classes)
        }

        static func state(_ store: Self, classes: [(Swift.String, Census.Repository.Class)]) async throws(ISO.`9075`.Error) {
            let slugs = classes.compactMap { name, stated in GitHub.Repository.Slug(name).map { ($0, stated) } }
            _ = try await store.state(
                slugs.map { ($0.0, Census.Repository.Statement(class: $0.1)) },
                placing: slugs.map { Census.Placement(repository: $0.0, visibility: .public, archived: false) },
                at: .init(secondsSinceUnixEpoch: 0)
            )
        }

        public func place(holding hidden: Swift.Set<Census.Repository.ID> = []) async throws(ISO.`9075`.Error) {
            try await Self.place(self, holding: hidden)
        }

        static func place(_ store: Self, holding hidden: Swift.Set<Census.Repository.ID>) async throws(ISO.`9075`.Error) {
            let placed = try await store.placements()
            var held = Swift.Set(placed.map { $0.repository.description.lowercased() })
            let closed = Swift.Set(hidden.map { $0.underlying.lowercased() })
            var placements = placed.filter { closed.contains($0.repository.description.lowercased()) }.map { placement in
                Census.Placement(
                    repository: placement.repository,
                    visibility: .private,
                    archived: placement.archived,
                    description: placement.description,
                    statement: placement.statement
                )
            }
            for repository in try await store.repositories() + Swift.Array(hidden) where held.insert(repository.underlying.lowercased()).inserted {
                guard let slug = GitHub.Repository.Slug(repository.underlying) else { continue }
                let visibility: GitHub.Repository.Visibility = closed.contains(repository.underlying.lowercased()) ? .private : .public
                placements.append(.init(repository: slug, visibility: visibility, archived: false))
            }
            let owners = Swift.Set(placements.map { $0.repository.owner.underlying }).sorted().map { GitHub.Owner.Login($0) }
            _ = try await store.place(.init(owners: owners, placements: placements, at: .init(secondsSinceUnixEpoch: 0), complete: false))
        }
    }
#endif
