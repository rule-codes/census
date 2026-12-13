extension Census.Shape {
    public struct Row: Hashable, Sendable {
        public let kind: Census.Declaration.Kind
        public let text: String
        public let bearer: Bearer

        public init(kind: Census.Declaration.Kind, text: String, bearer: Bearer) {
            self.kind = kind
            self.text = text
            self.bearer = bearer
        }
    }
}
