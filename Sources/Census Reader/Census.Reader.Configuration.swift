#if Reader
    public import Async_Fanout
    public import Census

    extension Census.Reader {
        public struct Configuration: Sendable {
            public var root: Swift.String
            public var output: Swift.String
            public var excluded: [Swift.String]
            public var fanout: Async.Fanout

            public init(
                root: Swift.String,
                output: Swift.String,
                excluded: [Swift.String] = [],
                fanout: Async.Fanout
            ) {
                self.root = root.count > 1 && root.hasSuffix("/") ? Swift.String(root.dropLast()) : root
                self.output = output
                self.excluded = excluded
                self.fanout = fanout
            }
        }
    }
#endif
