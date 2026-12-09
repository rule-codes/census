#if SQL
    public import Census
    import JSON
    public import SQL
    import SQL_Macros
    public import Tagged

    extension Census.Catalogue {
        /// One stored catalogue entry of a run, derived when the run or placements are written.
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
                self.depth = entry.depth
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
        /// The catalogue entry a stored row holds; none when the row names a class this build does not know.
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
                depth: record.depth,
                description: record.description,
                platforms: list(record.platforms),
                embeddedTarget: record.embeddedTarget,
                products: list(record.products),
                takes: list(record.takes).map { Census.Repository.ID($0) },
                taken: list(record.taken).map { Census.Repository.ID($0) }
            )
        }
    }
#endif
