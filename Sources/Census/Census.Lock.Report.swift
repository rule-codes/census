import Path
public import Tagged

extension Census.Lock {
    public struct Report: Hashable, Sendable {
        public let locks: [Entry]
        public let unread: [Census.Repository.ID]

        public init(locks: [Entry], unread: [Census.Repository.ID]) {
            self.locks = Self.ordered(locks)
            self.unread = unread.sorted { $0.underlying.utf8.lexicographicallyPrecedes($1.underlying.utf8) }
        }
    }
}

extension Census.Lock.Report {
    public func filtered(hiding hidden: (Census.Repository.ID) -> Bool, repository: Census.Repository.ID? = nil) -> Self {
        Self.filtered(self, hiding: hidden, repository: repository)
    }

    static func filtered(_ report: Self, hiding hidden: (Census.Repository.ID) -> Bool, repository: Census.Repository.ID?) -> Self {
        let lowered = repository?.underlying.lowercased()
        func shown(_ candidate: Census.Repository.ID) -> Bool {
            !hidden(candidate) && (lowered.map { candidate.underlying.lowercased() == $0 } ?? true)
        }
        return .init(locks: report.locks.filter { shown($0.repository) }, unread: report.unread.filter { shown($0) })
    }

    static func ordered(_ locks: [Census.Lock.Entry]) -> [Census.Lock.Entry] {
        func key(_ entry: Census.Lock.Entry) -> [String] {
            [entry.repository.underlying, entry.isInTests ? "1" : "0", entry.file.string, entry.owner.description, entry.name]
        }
        return locks.sorted { left, right in
            for (first, second) in zip(key(left), key(right)) where first != second {
                return first.utf8.lexicographicallyPrecedes(second.utf8)
            }
            return left.line < right.line
        }
    }
}
