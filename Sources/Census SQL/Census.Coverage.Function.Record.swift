#if SQL
    public import Cardinal
    import Path
    public import Census
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Coverage.Function {
        // UNFROZEN: A row of a table whose columns are still being designed.
        @Table("coverageFunctions")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let repository: String
            public let ordinal: Int
            public let target: String
            public let name: String
            public let file: String
            public let line: Int
            public let count: Int
            public let state: String

            public init(_ function: Census.Coverage.Function, of repository: Census.Repository.ID, at ordinal: Cardinal) {
                self.repository = repository.underlying.lowercased()
                self.ordinal = Int(clamping: ordinal)
                target = function.target
                name = function.name
                file = function.file?.string ?? ""
                line = function.line.underlying
                count = Int(clamping: function.count)
                state = function.state.rawValue
            }
        }
    }

    extension Census.Coverage.Function {
        public init?(_ record: Record) {
            guard let state = State(rawValue: record.state) else { return nil }
            let file: Path?
            do throws(Path.Error) {
                file = try Path(validating: record.file)
            } catch {
                file = nil
            }
            self.init(target: record.target, name: record.name, file: file, line: .init(record.line), count: Cardinal(UInt(max(0, record.count))), state: state)
        }
    }

    extension Census.Coverage.Function.Record {
        public static func of(_ repository: String) -> SQL::SQL.Where<Self> {
            Self.where { $0.repository.eq(repository) }
        }

        public static func removal(of repository: String) -> SQL::SQL.DeleteOf<Self> {
            Self.where { $0.repository.eq(repository) }.delete()
        }
    }

    extension Census.Coverage.Function.Record {
        public static func ordered(of repository: String) -> SQL::SQL.SelectOf<Self> {
            Self.where { $0.repository.eq(repository) }.order(by: \.ordinal)
        }
    }
#endif
