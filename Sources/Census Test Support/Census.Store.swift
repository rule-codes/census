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
    }
#endif
