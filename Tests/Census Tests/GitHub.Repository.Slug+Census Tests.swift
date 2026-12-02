import Census
import GitHub_Standard
import SPM_Standard
import Tagged
import Testing
import Text
import Version

@Suite struct `GitHub.Repository.Slug+Census Tests` {
    private func dependency(kind: Census.Package.Dependency.Kind = .url, _ location: String) -> Census.Package.Dependency {
        .init(package: "swift-molecules/swift-alpha-beta", identity: "swift-alpha", kind: kind, location: location)
    }

    @Test func `a URL dependency names its owner and repository, with or without the suffix`() {
        #expect(GitHub.Repository.Slug(dependency("https://github.com/swift-atoms/swift-alpha.git")) == GitHub.Repository.Slug("swift-atoms/swift-alpha"))
        #expect(GitHub.Repository.Slug(dependency("https://github.com/swift-atoms/swift-alpha"))?.description == "swift-atoms/swift-alpha")
    }

    @Test func `a URL dependency on another host names no repository of GitHub's`() {
        #expect(GitHub.Repository.Slug(dependency("https://invented.example/swift-atoms/swift-alpha.git")) == nil)
    }

    @Test func `a path dependency names no repository`() {
        #expect(GitHub.Repository.Slug(dependency(kind: .path, "/invented/swift-atoms/swift-alpha")) == nil)
    }

    @Test func `a location without an owner names no repository`() {
        #expect(GitHub.Repository.Slug(dependency("swift-alpha.git")) == nil)
    }
}
