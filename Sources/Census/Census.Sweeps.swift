public import Cardinal

extension Census {
    public struct Sweeps: Hashable, Sendable {
        public let database: Cardinal?
        public let sweeps: [Census.Sweep.Held]

        public init(database: Cardinal?, sweeps: [Census.Sweep.Held]) {
            self.database = database
            self.sweeps = sweeps
        }
    }
}
