import Census
import Package_Manager_Model
import Tagged
import Testing
import Text
import Version

@Suite struct `Census.Package.Fixture Tests` {
    @Test(arguments: [
        "swift-atoms/swift-alpha/Tests", "swift-atoms/swift-alpha/Tests/Fixtures/Beta", "swift-atoms/swift-alpha/Examples/Tests/Beta",
    ])
    func `a package under a Tests directory of its repository is a fixture`(_ path: String) {
        #expect(Census.Package.isFixture(.init(path), of: "swift-atoms/swift-alpha"))
    }

    @Test(arguments: [
        "swift-atoms/swift-alpha", "swift-atoms/swift-alpha/Benchmarks", "swift-atoms/swift-alpha/Tests Support",
        "swift-atoms/swift-alpha/TestsFixtures/Beta",
    ])
    func `a root package, and one nested elsewhere, is none`(_ path: String) {
        #expect(!Census.Package.isFixture(.init(path), of: "swift-atoms/swift-alpha"))
    }

    @Test func `a repository's own path does not make its packages fixtures`() {
        #expect(!Census.Package.isFixture("Tests/swift-alpha", of: "Tests/swift-alpha"))
        #expect(!Census.Package.isFixture("Tests/swift-alpha/Benchmarks", of: "Tests/swift-alpha"))
        #expect(Census.Package.isFixture("Tests/Beta", of: "."))
        #expect(!Census.Package.isFixture(".", of: "."))
    }
}
