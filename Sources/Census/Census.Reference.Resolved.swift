public import Cardinal
public import Package
public import Tagged

extension Census.Reference {
    public struct Resolved: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let from: Census.Declaration.Path
        public let member: String
        public let position: Census.Reference.Position
        public let type: Census.Declaration.Path
        public let declaring: Declaring
        public let isAmbiguous: Bool
        public var count: Cardinal

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            from: Census.Declaration.Path = [],
            member: String = "",
            position: Census.Reference.Position = .body,
            type: Census.Declaration.Path,
            declaring: Declaring,
            isAmbiguous: Bool = false,
            count: Cardinal = 1
        ) {
            self.package = package
            self.target = target
            self.from = from
            self.member = member
            self.position = position
            self.type = type
            self.declaring = declaring
            self.isAmbiguous = isAmbiguous
            self.count = count
        }
    }
}
