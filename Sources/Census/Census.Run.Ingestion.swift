public import Cardinal
public import Tagged

extension Census.Run {
    /// What ingesting a reading did.
    public struct Ingestion: Hashable, Sendable {
        public let run: Census.Run.ID
        /// Revisions whose facts were written.
        public let stored: Cardinal
        /// Revisions whose facts were already stored, and were not written again.
        public let known: Cardinal

        public init(run: Census.Run.ID, stored: Cardinal, known: Cardinal) {
            self.run = run
            self.stored = stored
            self.known = known
        }
    }
}
