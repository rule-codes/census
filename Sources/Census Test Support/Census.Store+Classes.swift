#if Store && Rules
    public import Census
    public import Census_Store
    import GitHub
    public import ISO_9075_Call_Level_Interface
    import Time

    extension Census.Store {
        /// States each repository of `classes`, by `owner/name`, as a public repository of that class, as census's
        /// inventory would before its runs are stored.
        public func state(classes: [(Swift.String, Census.Repository.Class)]) async throws(ISO.`9075`.Error) {
            let slugs = classes.compactMap { name, stated in GitHub.Repository.Slug(name).map { ($0, stated) } }
            _ = try await state(
                slugs.map { ($0.0, Census.Repository.Statement(class: $0.1)) },
                placing: slugs.map { Census.Placement(repository: $0.0, visibility: .public, archived: false) },
                at: .init(secondsSinceUnixEpoch: 0)
            )
        }
    }
#endif
