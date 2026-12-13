public import Cardinal
public import Tagged

extension Census.Thinning {
    public struct Import: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let target: String
        public let module: String
        public let files: Cardinal

        public init(repository: Census.Repository.ID, target: String, module: String, files: Cardinal) {
            self.repository = repository
            self.target = target
            self.module = module
            self.files = files
        }
    }
}
