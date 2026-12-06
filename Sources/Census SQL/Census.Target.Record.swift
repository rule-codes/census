#if SQL
    public import Cardinal
    public import Census
    import Package
    import Package_Manager_Model
    import Path
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Target {
        @Table("targets")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let revision: Int
            public let package: String
            public let name: String
            public let kind: String
            public let path: String?
            public let files: Int
            public let lines: Int
            /// The concept its name claims, which a rule compares with its package's and with another target's.
            public let concept: String
            /// Whether a library product of its package ships it: a library product names it, or a target that one
            /// ships depends on it. A rule about what a library declares asks these targets alone.
            public let exposed: Bool
            /// How many public members its sources declare, which the glue rule asks of a shipped target.
            public let members: Int
            /// The traits that gate every file, as a JSON array.
            public let gates: String
            /// The traits an `#if` of one of its files names, as a JSON array.
            public let reads: String

            public init(_ target: Census.Target, revision: Census.Revision.ID, exposed: Bool, members: Cardinal) {
                self.revision = revision.underlying
                package = target.package.underlying
                name = target.name.underlying
                kind = target.kind.rawValue
                path = target.path?.string
                files = Int(clamping: target.files)
                lines = Int(clamping: target.lines)
                concept = Package::Package.Concept(target.name).text
                self.exposed = exposed
                self.members = Int(clamping: members)
                gates = Census.Stored.list(target.gates)
                reads = Census.Stored.list(target.reads)
            }
        }
    }
#endif
