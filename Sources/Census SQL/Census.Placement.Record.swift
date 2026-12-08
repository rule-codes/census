#if SQL
    public import Census
    import GitHub
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Placement {
        /// A placement's row, unique by owner and name. Its owner is lowercased, as GitHub compares names, so a listing
        /// replaces an owner's rows by plain equality. It names no revision and no run: pruning the runs leaves it.
        @Table("placements")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let owner: String
            public let name: String
            public let visibility: String
            public let archived: Bool
            /// The class the repository states, and the destination it states with `pre-institute`.
            public let `class`: String?
            public let destination: String?
            /// When the listing that holds it was made.
            public let at: Time.Instant

            public init(_ placement: Census.Placement, at: Time.Instant) {
                owner = placement.repository.owner.underlying.lowercased()
                name = placement.repository.name.underlying
                visibility = placement.visibility.rawValue
                archived = placement.archived
                `class` = placement.class.map { Census.Repository.Word($0).description }
                destination = placement.class?.destination?.underlying
                self.at = at
            }
        }
    }

    extension Census.Placement {
        /// The placement a row holds; none when it names a visibility, a class or a destination this build does not
        /// read.
        public init?(_ record: Record) {
            guard let visibility = GitHub.Repository.Visibility(rawValue: record.visibility) else { return nil }
            var stated: Census.Repository.Class?
            if let word = record.class {
                guard
                    let name = Census.Repository.Word(rawValue: word),
                    let named = Census.Repository.Class(name, destination: record.destination.map { GitHub.Owner.Login($0) })
                else { return nil }
                stated = named
            }
            self.init(
                repository: GitHub.Repository.Slug(owner: .init(record.owner), name: .init(record.name)),
                visibility: visibility,
                archived: record.archived,
                class: stated
            )
        }
    }
#endif
