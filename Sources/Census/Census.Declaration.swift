public import Cardinal
public import Package
public import Path
public import Tagged
public import Text

extension Census {
    /// A type a target declares, read by syntax alone.
    public struct Declaration: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        /// Where it is declared; its last component is its name.
        public let path: Path
        public let kind: Kind
        public let access: Census.Access
        /// The names of its generic parameters.
        public let generics: [String]
        /// A protocol's associated types; none for any other kind.
        public let associated: [String]
        /// The number of cases of an enum; none for any other kind.
        public let cases: Cardinal?
        /// How many stored instance properties it declares.
        public let stored: Cardinal
        /// What it inherits or conforms to, each as written.
        public let inherits: [String]
        /// What a typealias names.
        public let aliased: String
        /// Whether an extension declares it.
        public let isInExtension: Bool
        /// The requirements of the `where` clause of the extension that declares it, as written, or empty. Two types
        /// of one path declared under different requirements are two types: `Tagged.Error where Tag == A` is not
        /// `Tagged.Error where Tag == B`.
        public let requirements: String
        /// The module a `Module::` selector on the enclosing extension names, or empty.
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
            self.requirements = requirements
            self.module = module
            self.condition = condition
            self.file = file
            self.line = line
        }
    }
}
