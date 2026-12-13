import Census
import Package
import Tagged
import Testing

@Suite struct `Package.Concept+Census Tests` {
    @Test func `a repository and the product named for it claim one concept`() {
        let repository = Package.Concept("invented/swift-alpha-beta" as Census.Repository.ID)
        #expect(repository == Package.Concept("Alpha Beta" as Package::Package.Product.Name))
        #expect(repository.text == "alphabeta")
    }

    @Test func `a repository without the prefix claims its whole name`() {
        #expect(Package.Concept("invented/delta.tool" as Census.Repository.ID).text == "deltatool")
    }

    @Test func `a name without the prefix claims what the name with it claims`() {
        let pairs: [(Census.Repository.ID, Census.Repository.ID)] = [
            ("invented/swift-alpha", "stack/alpha"),
            ("invented/swift-alpha-beta", "stack/alpha-beta"),
            ("invented/swift-authority-abc-1234", "stack/authority-abc-1234"),
            ("invented/swift-authority-12345", "stack/authority-12345"),
            ("invented/swift-authority-systems-64", "stack/authority-systems-64"),
        ]
        for (present, moved) in pairs { #expect(Package.Concept(present) == Package.Concept(moved)) }
        #expect(Package.Concept("stack/alpha" as Census.Repository.ID).text == "alpha")
        #expect(Package.Concept("stack/authority-abc-1234" as Census.Repository.ID).text == "authorityabc1234")
    }

    @Test func `a name without the prefix claims a path as the name with it does, and a standard's starts with its authority`() {
        func claims(_ repository: Census.Repository.ID, _ path: Census.Declaration.Path) -> Bool {
            path.isClaimed(by: repository)
        }
        #expect(claims("stack/x", "X"))
        #expect(claims("stack/x", "X.Y"))
        #expect(claims("stack/x-y", "X.Y.Z"))
        #expect(!claims("stack/x-y", "X"))
        #expect(!claims("stack/x-standard", "X"))
        #expect(claims("stack/x-standard", "X.Standard"))
        #expect(claims("stack/authority-abc-1234", "Authority.ABC.1234"))
        #expect(claims("stack/authority-abc-1234", "Authority.ABC.1234.Message"))
        #expect(!claims("stack/abc-1234", "Authority.ABC.1234"))
        #expect(claims("stack/authority-12345", "Authority.12345"))
        #expect(claims("stack/authority-systems-64", "Authority.Systems.64"))
        #expect(!claims("stack/systems-64", "Authority.Systems.64"))
        #expect(!claims("stack/x", "Alpha.X"))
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
