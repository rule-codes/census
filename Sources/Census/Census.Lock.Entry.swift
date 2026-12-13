public import Path
public import Tagged
public import Text

extension Census.Lock {
    // UNFROZEN: A row of a list whose columns are still being designed.
    public struct Entry: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let owner: Census.Declaration.Path
        public let name: String
        public let type: String
        public let isInTests: Bool
        public let reason: String
        public let file: Path
        public let line: Text.Line.Number

        public init(
            repository: Census.Repository.ID,
            owner: Census.Declaration.Path,
            name: String,
            type: String,
            isInTests: Bool = false,
            reason: String = "",
            file: Path,
            line: Text.Line.Number = 1
        ) {
            self.repository = repository
            self.owner = owner
            self.name = name
            self.type = type
            self.isInTests = isInTests
            self.reason = reason
            self.file = file
            self.line = line
        }
    }
}
