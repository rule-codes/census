extension Census.Catalogue {
    /// What whoever serves the catalogue says of the licence every library is under: one sentence, and where the
    /// licence is, with the words of the link.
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
