import Package
public import Tagged

extension Census.Declaration {
    /// Where a type is declared, as the names from the outermost in: `Alpha.Beta` is `["Alpha", "Beta"]`. A name is
    /// written without backticks and may itself hold a dot, so the components say more than their dotted spelling.
    public struct Path: Hashable, Sendable {
        public var components: [String]

        public init(_ components: [String] = []) {
            self.components = components
        }
    }
}

extension Census.Declaration.Path {
    /// The path a dotted spelling names, each dot taken as a separator. A flat table holds no more than this.
    public init(dotted text: some StringProtocol) {
        self.init(text.isEmpty ? [] : String(text).split(separator: "." as Character, omittingEmptySubsequences: false).map { String($0) })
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
    /// The dotted spelling, as a flat table holds it.
    public var description: String { components.joined(separator: ".") }
}

extension Census.Declaration.Path: Comparable {
    /// By dotted spelling, then by the components themselves: two paths can read alike and differ.
    public static func < (lhs: Self, rhs: Self) -> Bool {
        let (left, right) = (lhs.description, rhs.description)
        if left != right { return left < right }
        return lhs.components.lexicographicallyPrecedes(rhs.components)
    }
}

extension Census.Declaration.Path {
    /// Whether `repository`'s name claims the path: its leading components, read whole from the first, have the
    /// concept the name claims. `swift-x` claims `X` and `X.Y`; `swift-x-y` claims `X.Y` and `X.Y.Z` and not `X`;
    /// `swift-iso-9945` claims `ISO.9945`; `swift-rfc-3986` does not claim `IETF.RFC.3986`, which
    /// `swift-ietf-rfc-3986` does; `swift-x-standard` claims `X.Standard` and not `X`. A name without `swift-` claims
    /// what the name with it claims: `x-y` claims `X.Y`, and `ietf-rfc-3986` claims `IETF.RFC.3986`, so a standards
    /// package, whose name starts with its authority, claims the path under the authority. Components are compared whole,
    /// never as letters of the joined path, as `institute lint`'s `claimed path owner` reads a claim. A name that
    /// claims the empty concept claims nothing.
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
