import Cardinal
import Census
import Tagged
import Testing

@Suite struct `Census.Finding.Count Tests` {
    @Test func `a rule's count is of its own findings, their packages and their details`() {
        let findings: [Census.Finding] = [
            .init(rule: .duplicatePath, package: "invented/alpha", detail: "Alpha.Beta"),
            .init(rule: .duplicatePath, package: "invented/beta", detail: "Alpha.Beta"),
            .init(rule: .duplicatePath, package: "invented/beta", detail: "Gamma"),
            .init(rule: .gluePackage, package: "invented/alpha", detail: "alpha"),
        ]
        #expect(
            Census.Finding.Count(of: .duplicatePath, in: findings)
                == .init(rule: .duplicatePath, findings: 3, packages: 2, details: 2)
        )
        #expect(Census.Finding.Count(of: .packageCycle, in: findings) == .init(rule: .packageCycle, findings: 0, packages: 0, details: 0))
        #expect("\(Census.Finding.Count(of: .gluePackage, in: findings))" == "glue package: 1 findings, 1 packages, 1 details")
    }
}
