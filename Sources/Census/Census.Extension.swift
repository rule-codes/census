public import Cardinal
public import Package
public import Path
public import Tagged
public import Text

extension Census {
    public struct Extension: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let extended: Census.Declaration.Path
        public let module: String
        public let conformances: [String]
        public let requirements: String
        public let surface: Cardinal
        public let nested: Cardinal
        public let condition: String
        public let file: Path
        public let line: Text.Line.Number

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            extended: Census.Declaration.Path,
            module: String = "",
            conformances: [String] = [],
            requirements: String = "",
            surface: Cardinal = 0,
            nested: Cardinal = 0,
            condition: String = "",
            file: Path,
            line: Text.Line.Number = 1
        ) {
            self.package = package
            self.target = target
            self.extended = extended
            self.module = module
            self.conformances = conformances
            self.requirements = requirements
            self.surface = surface
            self.nested = nested
            self.condition = condition
            self.file = file
            self.line = line
        }
    }
}
