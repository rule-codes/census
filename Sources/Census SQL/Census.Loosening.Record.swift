#if SQL
    import Cardinal
    public import Census
    import Git
    import Path
    public import SQL
    import SQL_Macros
    import Tagged
    public import Time

    extension Census.Loosening {
        @Table("loosenings")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let commit: String
            public let file: String
            public let line: Int
            public let kind: String
            public let test: String
            public let named: Bool
            public let run: String
            public let at: Time.Instant

            public init(_ loosening: Census.Loosening) {
                repository = loosening.repository.underlying.lowercased()
                commit = loosening.commit.rawValue
                file = loosening.file.string
                line = Int(clamping: loosening.line)
                kind = loosening.kind
                test = loosening.test
                named = loosening.named
                run = loosening.run
                at = loosening.at
            }
        }
    }

    extension Census.Loosening {
        public init?(_ record: Record) {
            guard let commit = Git.Object.ID(rawValue: record.commit), let line = UInt(exactly: record.line) else { return nil }
            let file: Path
            do throws(Path.Error) {
                file = try Path(validating: record.file)
            } catch {
                return nil
            }
            self.init(
                repository: .init(record.repository),
                commit: commit,
                file: file,
                line: Cardinal(line),
                kind: record.kind,
                test: record.test,
                named: record.named,
                run: record.run,
                at: record.at
            )
        }
    }

    extension Census.Loosening.Record {
        public static func upsertion(_ rows: [Self]) -> SQL::SQL.Insert<Self, ()> {
            Self.insert(
                values: { rows },
                onConflict: { ($0.repository, $0.commit, $0.file, $0.line, $0.kind) },
                where: { _ in return [] },
                doUpdate: { row, excluded in
                    row.test = excluded.test
                    row.named = excluded.named
                    row.run = excluded.run
                    row.at = excluded.at
                },
                where: { row, excluded in row.at.gt(excluded.at) }
            )
        }

        public static func newest(of repository: String?) -> SQL::SQL.SelectOf<Self> {
            var found = Self.where { _ in true }
            if let repository { found = found.where { $0.repository.eq(repository) } }
            return found.order { ($0.at.desc(), $0.repository, $0.commit, $0.file, $0.line, $0.kind) }
        }
    }
#endif
