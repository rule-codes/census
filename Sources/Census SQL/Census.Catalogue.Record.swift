#if SQL
    import Cardinal
    public import Census
    import JSON
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Catalogue {
        @Table("runCatalogue")
        public struct Record: SQL::SQL.Table, Equatable, Sendable {
            public let run: Int
            public let repository: String
            public let `class`: String
            public let depth: Int
            public let description: String?
            public let platforms: String
            public let embeddedTarget: String?
            public let products: String
            public let takes: String
            public let taken: String

            public init(_ entry: Census.Catalogue.Entry, run: Census.Run.ID) {
                self.run = run.underlying
                self.repository = entry.repository.underlying
                self.class = entry.class.rawValue
                self.depth = Int(clamping: entry.depth)
                self.description = entry.description
                self.platforms = JSON.array(entry.platforms.map(JSON.string)).serialize()
                self.embeddedTarget = entry.embeddedTarget
                self.products = JSON.array(entry.products.map(JSON.string)).serialize()
                self.takes = JSON.array(entry.takes.map { JSON.string($0.underlying) }).serialize()
                self.taken = JSON.array(entry.taken.map { JSON.string($0.underlying) }).serialize()
            }
        }
    }

    extension Census.Catalogue.Entry {
        public init?(_ record: Census.Catalogue.Record) {
            guard let stated = Census.Repository.Class(rawValue: record.class) else { return nil }
            func list(_ text: Swift.String) -> [Swift.String] {
                do throws(JSON.Error) {
                    let parsed = try JSON.parse(text)
                    return parsed.array?.map { Swift.String($0) } ?? []
                } catch {
                    return []
                }
            }
            self.init(
                repository: .init(record.repository),
                class: stated,
                depth: Cardinal(UInt(max(0, record.depth))),
                description: record.description,
                platforms: list(record.platforms),
                embeddedTarget: record.embeddedTarget,
                products: list(record.products),
                takes: list(record.takes).map { Census.Repository.ID($0) },
                taken: list(record.taken).map { Census.Repository.ID($0) }
            )
        }
    }

    extension Census.Catalogue.Record {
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

    extension Census.Catalogue.Record {
        public static func depths(of run: Census.Run.ID) -> some SQL::SQL.Statement<(String, Int)> {
            Self.where { $0.run.eq(run.underlying) }.select { ($0.repository, $0.depth) }
        }

        public static func entry(of repository: Census.Repository.ID, in run: Census.Run.ID) -> SQL::SQL.Where<Self> {
            let lowered = repository.underlying.lowercased()
            return Self.where { $0.run.eq(run.underlying) && $0.repository.lower().eq(lowered) }
        }
    }
#endif
