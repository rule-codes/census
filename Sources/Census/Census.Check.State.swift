extension Census.Check {
    public enum State: String, CaseIterable, Hashable, Sendable {
        case green
        case red
        case excepted
        case empty
        case offplatform
        case notbuilt
        case notrun
    }
}

extension Census.Check.State: CustomStringConvertible {
    public var description: String { rawValue }
}

extension Census.Check.State {
    public var isVerdict: Bool { Bool(verdict: self) }

    public var isPassing: Bool { Bool(passing: self) }
}

extension Bool {
    init(verdict state: Census.Check.State) {
        self =
            switch state {
            case .green, .red, .excepted, .empty, .offplatform: true
            case .notbuilt, .notrun: false
            }
    }

    init(passing state: Census.Check.State) {
        self =
            switch state {
            case .green, .empty, .offplatform: true
            case .red, .excepted, .notbuilt, .notrun: false
            }
    }
}

extension Census.Check.State: LosslessStringConvertible {
    public init?(_ description: String) {
        self.init(rawValue: description)
    }
}
