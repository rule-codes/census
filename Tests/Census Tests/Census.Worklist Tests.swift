import Census
import Tagged
import Testing

@Suite struct `Census.Worklist Tests` {
    @Test func `the work list is the findings by package, then by rule as the rules are declared, then by detail`() {
        let findings: [Census.Finding] = [
            .init(rule: .duplicatePath, package: "invented/beta", detail: "Alpha"),
            .init(rule: .gluePackage, package: "invented/alpha", detail: "B Core"),
            .init(rule: .gluePackage, package: "invented/alpha", detail: "A Core"),
            .init(rule: .packageCycle, package: "invented/alpha", detail: "invented/zeta"),
            .init(rule: .kindPackage, package: "invented/a-b", detail: "invented/a"),
        ]
        let worklist = Census.Worklist(findings)
        #expect(worklist.items.map(\.package) == ["invented/a-b", "invented/alpha", "invented/alpha", "invented/alpha", "invented/beta"])
        #expect(worklist.items.map(\.rule) == [.kindPackage, .packageCycle, .gluePackage, .gluePackage, .duplicatePath])
        #expect(worklist.items.map(\.detail) == ["invented/a", "invented/zeta", "A Core", "B Core", "Alpha"])
        #expect(worklist.items.first?.action == Census.Rule.Action.fold.rawValue)
    }

    @Test func `packages stand lowest first, and those without a height last`() {
        let findings: [Census.Finding] = [
            .init(rule: .duplicatePath, package: "invented/alpha", detail: "A"),
            .init(rule: .duplicatePath, package: "invented/beta/Sub", detail: "B"),
            .init(rule: .duplicatePath, package: "invented/gamma", detail: "C"),
        ]
        let worklist = Census.Worklist(findings, depths: ["invented/alpha": 2, "invented/beta": 0])
        #expect(worklist.items.map(\.package) == ["invented/beta/Sub", "invented/alpha", "invented/gamma"])
    }

    @Test func `signals follow a package's findings; a dependent not built and reds with one first error fold`() {
        let signals: [Census.Signal.Found] = [
            .init(signal: .red, repository: "invented/alpha", kind: .linux, detail: "error: no such module"),
            .init(signal: .red, repository: "invented/beta", kind: .linux, detail: "error: no such module"),
            .init(signal: .red, repository: "invented/gamma", kind: .linux, detail: "it depends on alpha: it did not build"),
            .init(signal: .red, repository: "invented/delta", kind: .macos, detail: "it depends on alpha: it did not build"),
            .init(signal: .budget, repository: "invented/beta", kind: .linux, detail: "its tests took 12 s"),
        ]
        let findings: [Census.Finding] = [.init(rule: .duplicatePath, package: "invented/beta", detail: "Alpha")]
        let worklist = Census.Worklist(findings, signals: signals, depths: ["invented/alpha": 1, "invented/beta": 0])
        #expect(worklist.items.map(\.package) == ["invented/beta", "invented/beta", "invented/beta", "invented/delta"])
        #expect(worklist.items.map(\.source) == [.rule(.duplicatePath), .signal(.red), .signal(.budget), .signal(.red)])
        #expect(worklist.items[1].detail == "linux: error: no such module (the same first error in invented/alpha)")
        #expect(worklist.items[3].detail == "macos: it depends on alpha: it did not build")
    }

    @Test(arguments: Census.Signal.allCases)
    func `every signal has one action, and no two signals share one`(_ signal: Census.Signal) {
        #expect(Census.Signal.allCases.filter { Census.Signal.Action($0) == Census.Signal.Action(signal) } == [signal])
    }

    @Test(arguments: Census.Rule.allCases)
    func `every rule has one action, and no two rules share one`(_ rule: Census.Rule) {
        #expect(Census.Rule.allCases.filter { Census.Rule.Action($0) == Census.Rule.Action(rule) } == [rule])
    }
}
