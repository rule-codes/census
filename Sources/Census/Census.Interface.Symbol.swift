extension Census.Interface {
    public struct Symbol: Hashable, Sendable {
        public let module: String
        public let kind: String
        public let name: String
        public let declaration: String
        public let conformances: [String]

        public init(module: String, kind: String, name: String, declaration: String, conformances: [String] = []) {
            self.module = module
            self.kind = kind
            self.name = name
            self.declaration = declaration
            self.conformances = conformances
        }
    }
}
