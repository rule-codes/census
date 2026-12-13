public import Tagged

extension Census.Shape {
    public struct Rows: Hashable, Sendable {
        public let rows: [Row]
        public let unread: [Census.Repository.ID]

        public init(rows: [Row], unread: [Census.Repository.ID]) {
            self.rows = rows
            self.unread = unread
        }
    }
}

extension Census.Shape.Rows {
    public func report(hiding hidden: (Census.Repository.ID) -> Bool, repository: Census.Repository.ID? = nil) -> Census.Shape.Report {
        Self.report(self, hiding: hidden, repository: repository)
    }

    static func report(
        _ rows: Self,
        hiding hidden: (Census.Repository.ID) -> Bool,
        repository: Census.Repository.ID?
    ) -> Census.Shape.Report {
        .init(
            shapes: Census.Shape.filtered(Census.Shape.grouped(rows.rows, hiding: hidden), repository: repository),
            unread: rows.unread.filter { !hidden($0) }.sorted { $0.underlying.utf8.lexicographicallyPrecedes($1.underlying.utf8) }
        )
    }
}
