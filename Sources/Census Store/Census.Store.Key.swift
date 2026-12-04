#if Store
    import Census
    import Git
    import Tagged

    extension Census.Store {
        /// What makes a clean revision the same revision: its repository, its head, and the version of the reader
        /// that read it.
        struct Key: Hashable {
            let repository: String
            let head: String
            let reader: Int
        }
    }

    extension Census.Store.Key {
        init(_ revision: Census.Revision) {
            self.init(repository: revision.repository.id.underlying, head: revision.commit.rawValue, reader: Census.Revision.Facts.version.underlying)
        }
    }
#endif
