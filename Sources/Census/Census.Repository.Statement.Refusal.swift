extension Census.Repository.Statement {
    public struct Refusal: Swift.Error, Hashable, Sendable {
        public let unplaced: [String]

        public init(unplaced: [String]) {
            self.unplaced = unplaced
        }
    }
}

extension Census.Repository.Statement.Refusal: CustomStringConvertible {
    public var description: String {
        "census's inventory holds none of \(unplaced.joined(separator: ", ")); say where each is held: its visibility and whether it is archived"
    }
}
