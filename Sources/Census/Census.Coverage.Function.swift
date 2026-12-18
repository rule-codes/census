public import Cardinal
public import Path
public import Tagged

extension Census.Coverage {
    // UNFROZEN: A record of fields still being designed.
    public struct Function: Hashable, Sendable {
        public let target: String
        public let name: String
        public let file: Path?
        public let line: Line
        public let count: Cardinal
        public let state: State

        public init(target: String, name: String, file: Path? = nil, line: Line = 0, count: Cardinal = 0, state: State) {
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
