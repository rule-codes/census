#if Store
    import Census
    import Census_Rules
    import Git
    import Tagged

    extension Census.Query.Writing {
        struct Key: Hashable {
            let repository: Swift.String
            let head: Swift.String
            let reader: Swift.Int
        }
    }

    extension Census.Query.Writing.Key {
        init(_ revision: Census.Revision) {
            self.init(repository: revision.repository.id.underlying, head: revision.commit.rawValue, reader: Census.Revision.Facts.version.underlying)
        }
    }
#endif
