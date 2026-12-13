extension Census.Catalogue {
    public struct Licence: Hashable, Sendable {
        public let text: String
        public let address: String
        public let label: String

        public init(text: String, address: String, label: String) {
            self.text = text
            self.address = address
            self.label = label
        }
    }
}
