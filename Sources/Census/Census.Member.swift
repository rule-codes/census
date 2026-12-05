public import Package
public import Path
public import Tagged
public import Text

extension Census {
    /// A function, initializer, property, subscript or enum case that is not local to a body.
    public struct Member: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        /// The type it belongs to; empty at file scope.
        public let owner: Census.Declaration.Path
        /// Whether an extension declares it directly.
        public let isInExtension: Bool
        public let kind: Kind
        /// Spelled as a reference: `parse(_:from:)`.
        public let name: String
        public let access: Census.Access
        public let isStatic: Bool
        public let isMutating: Bool
        public let isAsync: Bool
        /// Empty, `throws`, `rethrows` or the written error type.
        public let thrown: String
        /// The names of its generic parameters.
        public let generics: [String]
        /// The type of each parameter as written, default values dropped.
        public let parameters: [String]
        /// The name each parameter has inside the body: its second name, or its label when it writes one name. As
        /// many as `parameters`; an enum case's unnamed associated value has `_`.
        public let names: [String]
        /// The default value of each parameter as written, each run of whitespace as one space; empty for a parameter
        /// without one. As many as `parameters`.
        public let defaults: [String]
        public let result: String
        /// Whether it is a stored property.
        public let isStored: Bool
        public let condition: String
        public let file: Path
        public let line: Text.Line.Number

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            owner: Census.Declaration.Path,
            isInExtension: Bool = false,
            kind: Kind = .func,
            name: String,
            access: Census.Access = .public,
            isStatic: Bool = false,
            isMutating: Bool = false,
            isAsync: Bool = false,
            thrown: String = "",
            generics: [String] = [],
            parameters: [String] = [],
            names: [String]? = nil,
            defaults: [String]? = nil,
            result: String = "",
            isStored: Bool = false,
            condition: String = "",
            file: Path,
            line: Text.Line.Number = 1
        ) {
            self.package = package
            self.target = target
            self.owner = owner
            self.isInExtension = isInExtension
            self.kind = kind
            self.name = name
            self.access = access
            self.isStatic = isStatic
            self.isMutating = isMutating
            self.isAsync = isAsync
            self.thrown = thrown
            self.generics = generics
            self.parameters = parameters
            self.names = names ?? parameters.map { _ in "_" }
            self.defaults = defaults ?? parameters.map { _ in "" }
            self.result = result
            self.isStored = isStored
            self.condition = condition
            self.file = file
            self.line = line
        }
    }
}
