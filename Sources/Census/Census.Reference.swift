public import Cardinal
public import Package
public import Tagged

extension Census {
    /// A type name as a target writes it, by where it is written.
    public struct Reference: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        /// The type it is written in; empty at file scope.
        public let from: Census.Declaration.Path
        /// The member whose head writes it, spelled as a reference (`parse(_:from:)`); empty when no member's head
        /// does: in a body, an inheritance clause, an extension's head or a typealias.
        public let member: String
        public let written: Name
        public let position: Position
        /// Whether its first name is a generic parameter or an associated type in scope.
        public let isGeneric: Bool
        /// How often the target writes it so.
        public var count: Cardinal

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            from: Census.Declaration.Path = [],
            member: String = "",
            written: Name,
            position: Position = .body,
            isGeneric: Bool = false,
            count: Cardinal = 1
        ) {
            self.package = package
            self.target = target
            self.from = from
            self.member = member
            self.written = written
            self.position = position
            self.isGeneric = isGeneric
            self.count = count
        }
    }
}
