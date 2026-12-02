import Census
import Tagged
import Testing

@Suite struct `Census.Rule Tests` {
    @Test func `findings are ordered by their bytes, where a language's collation would skip the hyphen`() {
        let hyphen = Census.Finding(rule: .gluePackage, package: "invented/swift-a-c", detail: "A Core")
        let plain = Census.Finding(rule: .gluePackage, package: "invented/swift-ab", detail: "A Core")
        let upper = Census.Finding(rule: .gluePackage, package: "invented/Swift", detail: "A Core")
        #expect(Census.Rule.ordered([plain, hyphen, upper]) == [upper, hyphen, plain])
    }

    @Test func `a package's findings follow each other by detail, and a duplicate path's by path`() {
        let targets: [Census.Finding] = [
            .init(rule: .gluePackage, package: "invented/beta", detail: "A Core"),
            .init(rule: .gluePackage, package: "invented/alpha", detail: "B Core"),
            .init(rule: .gluePackage, package: "invented/alpha", detail: "A Core"),
        ]
        #expect(Census.Rule.ordered(targets) == [targets[2], targets[1], targets[0]])
        let paths: [Census.Finding] = [
            .init(rule: .duplicatePath, package: "invented/alpha", detail: "Beta"),
            .init(rule: .duplicatePath, package: "invented/beta", detail: "Alpha"),
            .init(rule: .duplicatePath, package: "invented/alpha", detail: "Alpha"),
        ]
        #expect(Census.Rule.ordered(paths) == [paths[2], paths[1], paths[0]])
    }
}
