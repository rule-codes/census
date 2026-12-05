import Census
import Package
import Tagged
import Testing

@Suite struct `Package.Concept+Census Tests` {
    @Test func `a repository and the product named for it claim one concept`() {
        let repository = Package.Concept("swift-molecules/swift-alpha-beta" as Census.Repository.ID)
        #expect(repository == Package.Concept("Alpha Beta" as Package::Package.Product.Name))
        #expect(repository.text == "alphabeta")
    }

    @Test func `a repository without the prefix claims its whole name`() {
        #expect(Package.Concept("invented/delta.tool" as Census.Repository.ID).text == "deltatool")
    }

    @Test func `a name without the prefix claims what the name with it claims`() {
        let pairs: [(Census.Repository.ID, Census.Repository.ID)] = [
            ("swift-atoms/swift-alpha", "rule-codes/alpha"),
            ("swift-molecules/swift-alpha-beta", "rule-codes/alpha-beta"),
            ("swift-standards/swift-authority-abc-1234", "rule-codes/authority-abc-1234"),
            ("swift-standards/swift-authority-12345", "rule-codes/authority-12345"),
            ("swift-standards/swift-authority-systems-64", "rule-codes/authority-systems-64"),
        ]
        for (present, moved) in pairs { #expect(Package.Concept(present) == Package.Concept(moved)) }
        #expect(Package.Concept("rule-codes/alpha" as Census.Repository.ID).text == "alpha")
        #expect(Package.Concept("rule-codes/authority-abc-1234" as Census.Repository.ID).text == "authorityabc1234")
    }

    @Test func `a name without the prefix claims a path as the name with it does, and a standard's starts with its authority`() {
        func claims(_ repository: Census.Repository.ID, _ path: Census.Declaration.Path) -> Bool {
            path.isClaimed(by: repository)
        }
        #expect(claims("rule-codes/x", "X"))
        #expect(claims("rule-codes/x", "X.Y"))
        #expect(claims("rule-codes/x-y", "X.Y.Z"))
        #expect(!claims("rule-codes/x-y", "X"))
        #expect(!claims("rule-codes/x-standard", "X"))
        #expect(claims("rule-codes/x-standard", "X.Standard"))
        #expect(claims("rule-codes/authority-abc-1234", "Authority.ABC.1234"))
        #expect(claims("rule-codes/authority-abc-1234", "Authority.ABC.1234.Message"))
        #expect(!claims("rule-codes/abc-1234", "Authority.ABC.1234"))
        #expect(claims("rule-codes/authority-12345", "Authority.12345"))
        #expect(claims("rule-codes/authority-systems-64", "Authority.Systems.64"))
        #expect(!claims("rule-codes/systems-64", "Authority.Systems.64"))
        #expect(!claims("rule-codes/x", "Alpha.X"))
    }

    @Test func `a repository's name claims a path when its leading components have the name's concept`() {
        func claims(_ repository: Census.Repository.ID, _ path: Census.Declaration.Path) -> Bool {
            path.isClaimed(by: repository)
        }
        #expect(claims("invented/swift-x", "X"))
        #expect(claims("invented/swift-x", "X.Y"))
        #expect(claims("invented/swift-x-y", "X.Y"))
        #expect(claims("invented/swift-x-y", "X.Y.Z"))
        #expect(!claims("invented/swift-x-y", "X"))
        #expect(!claims("invented/swift-x-standard", "X"))
        #expect(claims("invented/swift-x-standard", "X.Standard"))
        #expect(!claims("invented/swift-abc-1234", "Authority.ABC.1234.Message"))
        #expect(claims("invented/swift-authority-abc-1234", "Authority.ABC.1234.Message"))
        #expect(claims("invented/swift-abc-1234", "ABC.1234"))
        #expect(!claims("invented/swift-x", "Alpha.X"))
        #expect(claims("invented/swift-x-y", "XY.Z"))
        #expect(!claims("invented/swift-xy", "AX.YB"))
        #expect(!claims("invented/swift-standard", "Alpha"))
    }
}
