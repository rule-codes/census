public import Cardinal
public import Tagged

extension Census.Run {
    public struct Ingestion: Hashable, Sendable {
        public let run: Census.Run.ID
        public let stored: Cardinal
        public let known: Cardinal

        public init(run: Census.Run.ID, stored: Cardinal, known: Cardinal) {
            self.run = run
            self.stored = stored
            self.known = known
        }
    }
}
