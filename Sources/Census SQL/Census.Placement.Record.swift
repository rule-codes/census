#if SQL
    public import Census
    import GitHub
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Placement {
        /// A repository's row in census's inventory, unique by owner and name: where it is held and what the inventory
        /// states of it. Its owner is lowercased, as GitHub compares names. It names no revision and no run: pruning the
        /// runs leaves it.
        @Table("placements")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let owner: String
            public let name: String
            public let visibility: String
            public let archived: Bool
            /// What the repository is, in one line, as GitHub lists it; none when GitHub states none.
            public let description: String?
            /// The class the inventory states; none when it states none.
            public let `class`: String?
            /// The family of its README; none when none is stated.
            public let readme: String?
            /// The platforms it builds for, joined by commas; none is every platform.
            public let platforms: String?
            /// The target the Embedded sweep builds; none when none is stated.
            public let embeddedTarget: String?
            /// A fork's upstream; none when it is no fork.
            public let upstream: String?
            /// The upstream version a fork matches; none when it is no fork.
            public let matches: String?
            /// How its CI runs when not as the fleet's; none when it runs as the fleet's.
            public let ci: String?
            /// When the listing that holds it was made.
            public let at: Time.Instant

            public init(_ placement: Census.Placement, at: Time.Instant) {
                owner = placement.repository.owner.underlying.lowercased()
                name = placement.repository.name.underlying
                visibility = placement.visibility.rawValue
                archived = placement.archived
                description = placement.description
                let statement = placement.statement
                `class` = statement.class?.rawValue
                readme = statement.readme
                platforms = statement.platforms.isEmpty ? nil : statement.platforms.joined(separator: ",")
                embeddedTarget = statement.embeddedTarget
                upstream = statement.upstream
                matches = statement.matches
                ci = statement.ci
                self.at = at
            }
        }
    }

    extension Census.Placement {
        /// The placement a row holds, without a depth; none when it names a visibility or a class this build does not
        /// read.
        public init?(_ record: Record) {
            guard let visibility = GitHub.Repository.Visibility(rawValue: record.visibility) else { return nil }
            var stated: Census.Repository.Class?
            if let word = record.class {
                guard let named = Census.Repository.Class(rawValue: word) else { return nil }
                stated = named
            }
            self.init(
                repository: GitHub.Repository.Slug(owner: .init(record.owner), name: .init(record.name)),
                visibility: visibility,
                archived: record.archived,
                description: record.description,
                statement: .init(
                    class: stated,
                    readme: record.readme,
                    platforms: record.platforms.map { $0.split(separator: ",").map(String.init) } ?? [],
                    embeddedTarget: record.embeddedTarget,
                    upstream: record.upstream,
                    matches: record.matches,
                    ci: record.ci
                )
            )
        }
    }

    extension Census.Placement.Record {
        /// The row with what `other` states in the place of what it states: where it is held, its description, and
        /// when, stay its own.
        public func stating(_ other: Self) -> Self {
            guard let placement = Census.Placement(self), let stated = Census.Placement(other) else { return self }
            return .init(
                Census.Placement(
                    repository: placement.repository,
                    visibility: placement.visibility,
                    archived: placement.archived,
                    description: placement.description,
                    statement: stated.statement
                ),
                at: at
            )
        }
    }
#endif
