import Cardinal
import Census
import Git
import Testing
import Time

@Suite struct `Census.Readiness Tests` {
    static let head = Git.Object.ID(rawValue: Swift.String(repeating: "a", count: 40))!
    static let other = Git.Object.ID(rawValue: Swift.String(repeating: "b", count: 40))!

    static func check(_ kind: Census.Check.Kind, _ state: Census.Check.State, head: Git.Object.ID = head, at: Int64 = 1) -> Census.Check {
        .init(repository: "invented/alpha", head: head, kind: kind, state: state, detail: "", run: "", at: .init(secondsSinceUnixEpoch: at))
    }

    static func lint(_ tool: Census.Lint.Tool, _ findings: Cardinal, head: Git.Object.ID = head) -> Census.Lint {
        .init(repository: "invented/alpha", head: head, tool: tool, findings: findings, run: "", at: .init(secondsSinceUnixEpoch: 1))
    }

    static var clean: [Census.Lint] {
        Census.Lint.Tool.allCases.map { lint($0, 0) }
    }

    static var green: [Census.Check] {
        Census.Check.Kind.allCases.map { check($0, .green) }
    }

    @Test func `a repository whose every gate holds at its head is ready`() {
        var checks = Self.green.filter { $0.kind != .windows && $0.kind != .allocations }
        checks += [Self.check(.windows, .offplatform), Self.check(.allocations, .empty)]
        let readiness = Census.Readiness(repository: "invented/alpha", head: Self.head, checks: checks, lint: Self.clean)
        #expect(readiness.missing == [])
        #expect(readiness.isReady)
    }

    @Test func `a kind with no check at the head is read from its latest verdict at an older head`() {
        let linux = Self.green.filter { $0.kind == .linux }
        let earlier = Self.green.filter { $0.kind != .linux }.map { Self.check($0.kind, $0.state, head: Self.other, at: 2) } + [Self.check(.macos, .red, head: Self.other, at: 1)]
        let readiness = Census.Readiness(repository: "invented/alpha", head: Self.head, checks: linux, lint: Self.clean, earlier: earlier)
        #expect(readiness.missing == [])
        let reddened = Census.Readiness(
            repository: "invented/alpha",
            head: Self.head,
            checks: linux,
            lint: Self.clean,
            earlier: earlier + [Self.check(.macos, .red, head: Self.other, at: 3)]
        )
        #expect(reddened.missing.count == 1)
        #expect(reddened.missing.first?.hasPrefix("macos:") == true)
        #expect(Census.Readiness(repository: "invented/alpha", head: Self.head, checks: linux, lint: Self.clean).missing.contains { $0.hasSuffix(": no check") })
    }

    @Test func `what is missing names each gate that does not hold`() {
        var checks = Self.green.filter { ![.macos, .windows, .validate, .allocations].contains($0.kind) }
        checks += [Self.check(.macos, .red), Self.check(.validate, .excepted), Self.check(.allocations, .green, head: Self.other)]
        let readiness = Census.Readiness(
            repository: "invented/alpha",
            head: Self.head,
            checks: checks,
            lint: [Self.lint(.swiftLinter, 2), Self.lint(.swiftlint, 1), Self.lint(.swiftFormat, 0)]
        )
        #expect(
            readiness.missing == [
                "lint: 3 findings (swift-linter 2, swiftlint 1)", "macos: red", "windows: no check", "allocations: no check",
                "validate: excepted",
            ]
        )
        #expect(!readiness.isReady)
    }

    @Test func `a verdict of the head outlasts a later check that is none, and a later verdict wins`() {
        var checks = Self.green.filter { $0.kind != .macos && $0.kind != .linux }
        checks += [Self.check(.macos, .green, at: 1), Self.check(.macos, .notrun, at: 2)]
        checks += [Self.check(.linux, .green, at: 1), Self.check(.linux, .red, at: 2)]
        let readiness = Census.Readiness(repository: "invented/alpha", head: Self.head, checks: checks, lint: Self.clean)
        #expect(readiness.missing == ["linux: red"])
    }

    @Test func `a repository with no head, or a lint tool that did not measure its head, is not ready`() {
        #expect(Census.Readiness(repository: "invented/alpha", head: nil, checks: Self.green, lint: []).missing == ["no head read"])
        #expect(
            Census.Readiness(repository: "invented/alpha", head: Self.head, checks: Self.green, lint: [Self.lint(.swiftlint, 0)]).missing == [
                "lint: swift-linter not measured", "lint: swift-format not measured",
            ]
        )
        #expect(Census.Readiness(repository: "invented/alpha", head: Self.head, checks: Self.green, lint: Self.clean.map { _ in Self.lint(.swiftLinter, 0, head: Self.other) }).missing.count == 3)
    }
}
