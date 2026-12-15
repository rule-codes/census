public import Cardinal

extension Census.Hidden {
    public struct Sources: Hashable, Sendable {
        public let taskLocal: Cardinal
        public let global: Cardinal
        public let clock: Cardinal
        public let random: Cardinal
        public let environment: Cardinal
        public let files: Cardinal
        public let network: Cardinal
        public let processes: Cardinal

        public init(
            taskLocal: Cardinal,
            global: Cardinal,
            clock: Cardinal,
            random: Cardinal,
            environment: Cardinal,
            files: Cardinal,
            network: Cardinal,
            processes: Cardinal
        ) {
            self.taskLocal = taskLocal
            self.global = global
            self.clock = clock
            self.random = random
            self.environment = environment
            self.files = files
            self.network = network
            self.processes = processes
        }
    }
}

extension Census.Hidden.Sources {
    public static let names = ["task local", "global", "clock", "random", "environment", "files", "network", "processes"]
}

extension Array where Element == Cardinal {
    public init(_ sources: Census.Hidden.Sources) {
        self = [
            sources.taskLocal, sources.global, sources.clock, sources.random,
            sources.environment, sources.files, sources.network, sources.processes,
        ]
    }
}
