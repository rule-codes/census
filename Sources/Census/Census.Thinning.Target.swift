public import Cardinal
public import Tagged

extension Census.Thinning {
    public struct Target: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let `class`: Census.Repository.Class
        public let isNested: Bool
        public let target: String
        public let files: Cardinal
        public let lines: Cardinal

        public init(
            repository: Census.Repository.ID,
            class stated: Census.Repository.Class,
            isNested: Bool,
            target: String,
            files: Cardinal,
            lines: Cardinal
        ) {
            self.repository = repository
            self.class = stated
            self.isNested = isNested
            self.target = target
            self.files = files
            self.lines = lines
        }
    }
}
