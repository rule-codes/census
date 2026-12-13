public import Time

extension Census {
    public struct Harness: Hashable, Sendable {
        public let tool: String
        public let run: String
        public let rule: String
        public let at: Time.Instant
        public let results: [Result]

        public init(tool: String, run: String, rule: String, at: Time.Instant, results: [Result]) {
            self.tool = tool
            self.run = run
            self.rule = rule
            self.at = at
            self.results = results
        }
    }
}
