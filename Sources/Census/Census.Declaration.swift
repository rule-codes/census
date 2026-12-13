public import Cardinal
public import Package
public import Path
public import Tagged
public import Text

extension Census {
    // UNFROZEN: A record of fields still being designed.
    public struct Declaration: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let path: Path
        public let kind: Kind
        public let access: Census.Access
        public let generics: [String]
        public let associated: [String]
        public let cases: Cardinal?
        public let stored: Cardinal
        public let inherits: [String]
        public let aliased: String
        public let isInExtension: Bool
        public let isFrozen: Bool
        public let staysUnfrozen: Bool
        public let requirements: String
        public let module: String
        public let condition: String
        public let file: Path::Path
        public let line: Text.Line.Number

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            path: Path,
            kind: Kind = .struct,
            access: Census.Access = .public,
            generics: [String] = [],
            associated: [String] = [],
            cases: Cardinal? = nil,
            stored: Cardinal = 0,
            inherits: [String] = [],
            aliased: String = "",
            isInExtension: Bool = false,
            isFrozen: Bool = false,
            staysUnfrozen: Bool = false,
            requirements: String = "",
            module: String = "",
            condition: String = "",
            file: Path::Path,
            line: Text.Line.Number = 1
        ) {
            self.package = package
            self.target = target
            self.path = path
            self.kind = kind
            self.access = access
            self.generics = generics
            self.associated = associated
            self.cases = cases
            self.stored = stored
            self.inherits = inherits
            self.aliased = aliased
            self.isInExtension = isInExtension
            self.isFrozen = isFrozen
            self.staysUnfrozen = staysUnfrozen
            self.requirements = requirements
            self.module = module
            self.condition = condition
            self.file = file
            self.line = line
        }
    }
}

extension Census.Declaration {
    public var hasLayout: Bool { Bool(layout: self) }

    public func layout(of members: [Census.Member]) -> String { Self.layout(self, of: members) }

    static func layout(_ declaration: Self, of members: [Census.Member]) -> String {
        let own = members.filter { $0.owner == declaration.path && !$0.isStatic && !$0.isInExtension }
        switch declaration.kind {
        case .struct:
            return own.filter { $0.isStored && ($0.kind == .var || $0.kind == .let) }
                .map { "\($0.name): \(Census.Shape.written($0.result, generics: declaration.generics))" }
                .joined(separator: ", ")

        case .enum:
            return own.filter { $0.kind == .case }
                .map { member in
                    let values = member.parameters.enumerated().map { index, type in
                        let written = Census.Shape.written(type, generics: declaration.generics)
                        let label = index < member.names.count ? member.names[index] : "_"
                        return label == "_" ? written : "\(label): \(written)"
                    }
                    return values.isEmpty ? member.name : "\(member.name)(\(values.joined(separator: ", ")))"
                }
                .joined(separator: ", ")

        default:
            return ""
        }
    }
}

extension Bool {
    init(layout declaration: Census.Declaration) {
        self =
            switch declaration.kind {
            case .struct: true
            case .enum: (declaration.cases ?? 0) > 0
            default: false
            }
    }
}
