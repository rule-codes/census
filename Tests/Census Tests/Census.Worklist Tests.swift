import Census
import Tagged
import Testing

@Suite struct `Census.Worklist Tests` {
    @Test func `the work list is the findings by package, then by rule as the rules are declared, then by detail`() {
        let findings: [Census.Finding] = [
            .init(rule: .duplicatePath, package: "invented/beta", detail: "Alpha"),
            .init(rule: .gluePackage, package: "invented/alpha", detail: "B Core"),
            .init(rule: .gluePackage, package: "invented/alpha", detail: "A Core"),
            .init(rule: .layerDirection, package: "invented/alpha", detail: "swift-zeta"),
            .init(rule: .kindPackage, package: "invented/a-b", detail: "invented/a"),
        ]
        let worklist = Census.Worklist(findings)
        #expect(worklist.items.map(\.package) == ["invented/a-b", "invented/alpha", "invented/alpha", "invented/alpha", "invented/beta"])
        #expect(worklist.items.map(\.rule) == [.kindPackage, .layerDirection, .gluePackage, .gluePackage, .duplicatePath])
        #expect(worklist.items.map(\.detail) == ["invented/a", "swift-zeta", "A Core", "B Core", "Alpha"])
        #expect(worklist.items.first?.action == .fold)
    }

    @Test(arguments: Census.Rule.allCases)
    func `every rule has one action, and no two rules share one`(_ rule: Census.Rule) {
        #expect(Census.Rule.allCases.filter { Census.Rule.Action($0) == Census.Rule.Action(rule) } == [rule])
    }
}
