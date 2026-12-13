public import Cardinal
public import Package
public import Tagged

extension Census {
    public struct Reference: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let from: Census.Declaration.Path
        public let member: String
        public let written: Name
        public let position: Position
        public let isGeneric: Bool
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
