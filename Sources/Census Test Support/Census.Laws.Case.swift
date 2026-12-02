public import Cardinal
public import Census
import Census_Rules
import Census_Store
public import ISO_9075_Call_Level_Interface
import Tagged

extension Census.Laws {
    /// One thing the rules must answer over one invented fleet, on any engine.
    public struct Case: Sendable {
        public let law: String
        public let reading: Census.Run.Reading
        /// The rules asked.
        public let rules: [Census.Rule]
        public let expected: [Census.Finding]
        /// Whether the findings must come in the order given, or only be the same findings.
        public let ordered: Bool
        /// How many packages the store must hold after the fleet is ingested, where the law says so.
        public let packages: Cardinal?
        /// The kind packages the fleet must hold and where each must stand, where the law says so.
        public let kinds: [Census.Kind]?

        public init(
            _ law: String,
            _ reading: Census.Run.Reading,
            asking rules: [Census.Rule] = Census.Rule.allCases,
            finds expected: [Census.Finding],
            ordered: Bool = true,
            packages: Cardinal? = nil,
            kinds: [Census.Kind]? = nil
        ) {
            self.law = law
            self.reading = reading
            self.rules = rules
            self.expected = expected
            self.ordered = ordered
            self.packages = packages
            self.kinds = kinds
        }
    }
}

extension Census.Laws.Case: CustomStringConvertible {
    public var description: String { law }
}

extension Census.Laws {
    /// What `case` shows `database` breaking; nothing when it keeps the law. The schema must be installed. The fleet
    /// is ingested and asked in one write that is rolled back, so the database keeps no row of it and every case
    /// runs on the same database.
    public static func violations<Database: ISO.`9075`.Database>(
        of case: Case,
        on database: Database
    ) async throws(ISO.`9075`.Error) -> [Violation] {
        let (reading, rules) = (`case`.reading, `case`.rules)
        let (findings, packages, kinds) = try await database.withRollback { connection throws(ISO.`9075`.Error) in
            let ingestion = try Census.Store<Database>.ingest(reading, on: connection)
            return (
                try Census.Rules<Database>.findings(of: rules, in: ingestion.run, on: connection),
                try Census.Store<Database>.tally(on: connection).packages,
                try Census.Rules<Database>.kinds(in: ingestion.run, on: connection)
            )
        }
        var violations: [Violation] = []
        let same = `case`.ordered ? findings == `case`.expected : Set(findings) == Set(`case`.expected)
        if !same || findings.count != `case`.expected.count {
            violations.append(.init(law: `case`.law, expected: "\(`case`.expected)", actual: "\(findings)"))
        }
        if let expected = `case`.packages, packages != expected {
            violations.append(.init(law: "\(`case`.law): packages stored", expected: "\(expected)", actual: "\(packages)"))
        }
        if let expected = `case`.kinds, kinds != expected {
            violations.append(.init(law: "\(`case`.law): kinds", expected: "\(expected)", actual: "\(kinds)"))
        }
        return violations
    }
}
