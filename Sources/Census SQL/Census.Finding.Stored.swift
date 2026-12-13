#if SQL
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Finding {
        @Table("runFindings")
        public struct Stored: SQL::SQL.Table, Equatable, Sendable {
            public let run: Int
            public let rule: String
            public let package: String
            public let detail: String

            public init(_ finding: Census.Finding, run: Census.Run.ID) {
                self.run = run.underlying
                self.rule = finding.rule.rawValue
                self.package = finding.package.underlying
                self.detail = finding.detail
            }
        }
    }

    extension Census.Finding {
        public init?(_ stored: Stored) {
            guard let rule = Census.Rule(rawValue: stored.rule) else { return nil }
            self.init(rule: rule, package: .init(stored.package), detail: stored.detail)
        }
    }

    extension Census.Finding.Stored {
        public static func of(_ run: Census.Run.ID) -> SQL::SQL.Where<Self> {
            Self.where { $0.run.eq(run.underlying) }
        }

        public static func removal(of run: Census.Run.ID) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.run.eq(run.underlying) }.delete()
        }

        public static func removal(before oldest: Census.Run.ID) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.run < oldest.underlying }.delete()
        }

        public static var removal: SQL::SQL.DeleteOf<Self> {
            Self.delete()
        }
    }
#endif
