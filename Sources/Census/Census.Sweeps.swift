public import Cardinal

extension Census {
    /// The sweeps kept, newest first, and the size of the database that holds the census, in bytes, when the host
    /// can measure it.
    public struct Sweeps: Hashable, Sendable {
        public let database: Cardinal?
        public let sweeps: [Census.Sweep.Held]

        public init(database: Cardinal?, sweeps: [Census.Sweep.Held]) {
            self.database = database
            self.sweeps = sweeps
        }
    }
}
