extension Census.Repository {
    public enum Layer: String, CaseIterable, Hashable, Sendable {
        case standard
        case retry
        case system
        case joined
        case kernel
    }
}

extension Census.Repository.Layer {
    public static func rank(of layer: Self) -> Int {
        switch layer {
        case .standard: 0
        case .retry, .system: 1
        case .joined: 2
        case .kernel: 3
        }
    }

    public static func admits(_ holder: Self, taking held: Self) -> Bool {
        held == holder || rank(of: held) < rank(of: holder)
    }

    public static var crossings: [(holder: Self, held: Self)] {
        var crossings: [(holder: Self, held: Self)] = []
        for holder in allCases {
            for held in allCases where !admits(holder, taking: held) {
                crossings.append((holder, held))
            }
        }
        return crossings
    }
}

extension Census.Repository.Layer: CustomStringConvertible {
    public var description: String { rawValue }
}

extension Census.Repository.Layer: LosslessStringConvertible {
    public init?(_ description: String) {
        self.init(rawValue: description)
    }
}
