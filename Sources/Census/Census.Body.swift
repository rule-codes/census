public import Package
public import Tagged

extension Census {
    public struct Body: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let owner: Census.Declaration.Path
        public let member: String
        public let highest: Census.Package.ID?

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            owner: Census.Declaration.Path,
            member: String,
            highest: Census.Package.ID? = nil
        ) {
            self.package = package
            self.target = target
            self.owner = owner
            self.member = member
            self.highest = highest
        }
    }
}

extension Census.Body {
    public static let classes: [Census.Repository.Class] = [.product, .instance, .host]

    public static func declaration(_ body: Self) -> String {
        body.owner.components.isEmpty ? body.member : "\(body.owner).\(body.member)"
    }
}
