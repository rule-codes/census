public import Cardinal
public import Tagged

extension Census.Coverage {
    // UNFROZEN: A record of fields still being designed.
    public struct Function: Hashable, Sendable {
        public let target: String
        public let name: String
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository the coverage was read from, written with / on every platform, as the coverage report states it.
        public let file: String
        public let line: Line
        public let count: Cardinal
        public let state: State

        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository the coverage was read from, written with / on every platform, as the coverage report states it.
        public init(target: String, name: String, file: String = "", line: Line = 0, count: Cardinal = 0, state: State) {
            self.target = target
            self.name = name
            self.file = file
            self.line = line
            self.count = count
            self.state = state
        }
    }
}

extension Census.Coverage.Function {
    public typealias Line = Tagged<Census.Coverage.Function, Int>
}
