#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Census
    import Testing

    extension Allocations {
        static let tags = ["v1.2.0", "0.9.1", "2.0.0-beta.1", "1.10.3", "notes"]

        @Test
        func `Census.Declaration.Path.init(stringLiteral:) keeps one array of components`() {
            Self.record("Census.Declaration.Path.init(stringLiteral:)", expected: 1) { Benchmark.consume(Census.Declaration.Path(stringLiteral: "IETF.RFC.Value")) }
        }

        @Test
        func `Census.Reference.Name.init(stringLiteral:) keeps one array of components`() {
            Self.record("Census.Reference.Name.init(stringLiteral:)", expected: 1) { Benchmark.consume(Census.Reference.Name(stringLiteral: "Buffer::Buffer.Ring")) }
        }

        @Test
        func `Census.Repository.Statement.latest(of:) parses each tag as a version`() {
            Self.record("Census.Repository.Statement.latest(of:)", expected: 25) { Benchmark.consume(Census.Repository.Statement.latest(of: Self.tags)) }
        }
    }
#endif
