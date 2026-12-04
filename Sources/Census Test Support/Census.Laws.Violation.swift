#if Store && Rules
    public import Census
    import Tagged

    extension Census.Laws {
        /// One law a database broke.
        public struct Violation: Hashable, Sendable {
            public let law: String
            public let expected: String
            public let actual: String
        }
    }

    extension Census.Laws.Violation: CustomStringConvertible {
        public var description: String { "\(law): expected \(expected), got \(actual)" }
    }
#endif
