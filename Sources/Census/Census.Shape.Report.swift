public import Tagged

extension Census.Shape {
    public struct Report: Hashable, Sendable {
        public let shapes: [Census.Shape]
        public let unread: [Census.Repository.ID]

        public init(shapes: [Census.Shape], unread: [Census.Repository.ID]) {
            self.shapes = shapes
            self.unread = unread
        }
    }
}
