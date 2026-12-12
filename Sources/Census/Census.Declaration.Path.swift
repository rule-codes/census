import Package
public import Tagged

extension Census.Declaration {
    public struct Path: Hashable, Sendable {
        public var components: [String]

        public init(_ components: [String] = []) {
            self.components = components
        }
    }
}

extension Census.Declaration.Path {
    public init(dotted text: some StringProtocol) {
        var components: [String] = []
        if !text.isEmpty {
            components.reserveCapacity(text.utf8.count(where: { $0 == UInt8(ascii: ".") }) + 1)
            var start = text.startIndex
            while let dot = text[start...].firstIndex(of: ".") {
                components.append(String(text[start..<dot]))
                start = text.index(after: dot)
            }
            components.append(String(text[start...]))
        }
        self.init(components)
    }
}

extension Census.Declaration.Path: ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: String...) {
        self.init(elements)
    }
}

extension Census.Declaration.Path: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(dotted: value)
    }
}

extension Census.Declaration.Path: CustomStringConvertible {
    public var description: String { components.joined(separator: ".") }
}

extension Census.Declaration.Path: Comparable {
    public static func < (lhs: Self, rhs: Self) -> Bool {
        let (left, right) = (lhs.description, rhs.description)
        if left != right { return left < right }
        return lhs.components.lexicographicallyPrecedes(rhs.components)
    }
}

extension Census.Declaration.Path {
    public func isClaimed(by repository: Census.Repository.ID) -> Bool {
        let claimed = Package::Package.Concept(repository).text
        guard !claimed.isEmpty else { return false }
        var run = ""
        for component in components {
            run += Package::Package.Concept(type: [component]).text
            if run == claimed { return true }
            if run.count >= claimed.count { return false }
        }
        return false
    }
}
