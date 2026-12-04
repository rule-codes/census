#if SQL
    import Cardinal
    public import Census
    import Package
    import Path
    public import SQL
    import SQL_Macros
    public import Tagged
    import Text

    extension Census.Declaration {
        /// A public declaration, with what the rules join on. The store keeps a revision's public declarations alone: no
        /// rule asks of another.
        @Table("declarations")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let target: String
            public let path: String
            public let kind: String
            public let cases: Int?
            public let requirements: String
            /// The concept its dotted path claims, which a rule compares with its package's.
            public let concept: String
            /// The concept the path around it claims: its own without its last name, and empty for a top-level type.
            public let enclosing: String
            /// Whether the name of its repository claims its path, which `duplicate path` asks of each declaring package.
            public let claimed: Bool

            public init(_ declaration: Census.Declaration, revision: Census.Revision.ID, repository: Census.Repository.ID) {
                self.revision = revision.underlying
                package = declaration.package.underlying
                target = declaration.target.underlying
                path = declaration.path.description
                kind = declaration.kind.rawValue
                cases = declaration.cases.map { Int(clamping: $0) }
                requirements = declaration.requirements
                concept = Package::Package.Concept(type: declaration.path.components).text
                enclosing = Package::Package.Concept(type: declaration.path.components.dropLast()).text
                claimed = declaration.path.isClaimed(by: repository)
            }
        }
    }
#endif
