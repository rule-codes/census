import Census
import GitHub_Standard
import Git_Standard
import Package
import Path
import SPM_Standard
import Tagged
import Testing

@Suite struct `Census.Revision.Facts Tests` {
    @Test func `a target is exposed when a library product names it or an exposed target depends on it, and not when only a test or a macro does`() throws {
        let package: Census.Package.ID = "invented/swift-alpha"
        let slug = GitHub.Repository.Slug(owner: "invented", name: "swift-alpha")
        let commit = try #require(Git.Object.ID(rawValue: Swift.String(repeating: "0", count: 40)))
        let facts = Census.Revision.Facts(
            revision: .init(repository: .init(id: .init(slug.description), origin: slug, organization: "invented"), commit: commit),
            products: [
                .init(package: package, name: "Alpha", targets: ["Alpha"]),
                .init(package: package, name: "alpha-tool", kind: .executable, targets: ["Tool"]),
            ],
            targets: [
                .init(package: package, name: "Alpha", path: "Sources/Alpha"),
                .init(package: package, name: "Alpha Inner", path: "Sources/Alpha Inner"),
                .init(package: package, name: "Alpha Helper", path: "Sources/Alpha Helper"),
                .init(package: package, name: "Tool", kind: .executable, path: "Sources/Tool"),
                .init(package: package, name: "Alpha Tests", kind: .test, path: "Tests/Alpha Tests"),
                .init(package: package, name: "Alpha Macros", kind: .macro, path: "Sources/Alpha Macros"),
                .init(package: package, name: "Alpha Macro Core", path: "Sources/Alpha Macro Core"),
            ],
            targetDependencies: [
                .init(package: package, target: "Alpha", kind: .target, name: "Alpha Inner"),
                .init(package: package, target: "Alpha Tests", kind: .target, name: "Alpha Helper"),
                .init(package: package, target: "Tool", kind: .target, name: "Alpha Helper"),
                .init(package: package, target: "Alpha", kind: .target, name: "Alpha Macros"),
                .init(package: package, target: "Alpha Macros", kind: .target, name: "Alpha Macro Core"),
            ]
        )
        #expect(facts.exposed == [.init(package: package, target: "Alpha"), .init(package: package, target: "Alpha Inner")])
    }
}
