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
        @Table("declarations")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let target: String
            public let path: String
            public let kind: String
            public let cases: Int?
            public let requirements: String
            public let concept: String
            public let enclosing: String
            public let claimed: Bool
            public let shape: String

            public init(
                _ declaration: Census.Declaration,
                revision: Census.Revision.ID,
                repository: Census.Repository.ID,
                shape: String = ""
            ) {
                self.shape = shape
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
