public import Cardinal
public import Package
public import Tagged

extension Census {
    /// A module a target imports, once per spelling of the import.
    public struct Import: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Target.Name
        public let module: String
        /// The access level the import writes; none when it writes none.
        public let access: Census.Access?
        public let isExported: Bool
        public let attributes: [String]
        public let condition: String
        /// How many files of the target spell it so.
        public var files: Cardinal

        public init(
            package: Census.Package.ID,
            target: Package::Target.Name,
            module: String,
            access: Census.Access? = nil,
            isExported: Bool = false,
            attributes: [String] = [],
            condition: String = "",
            files: Cardinal = 1
        ) {
            self.package = package
            self.target = target
            self.module = module
            self.access = access
            self.isExported = isExported
            self.attributes = attributes
            self.condition = condition
            self.files = files
        }
    }
}
