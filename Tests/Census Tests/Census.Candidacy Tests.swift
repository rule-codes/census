import Cardinal
import Census
import Git
import Testing
import Time

@Suite struct `Census.Candidacy Tests` {
    static let head = Git.Object.ID(rawValue: Swift.String(repeating: "a", count: 40))!
    static let older = Git.Object.ID(rawValue: Swift.String(repeating: "b", count: 40))!

    static func check(_ kind: Census.Check.Kind, _ state: Census.Check.State, head: Git.Object.ID = older, at: Int64 = 1) -> Census.Check {
        .init(repository: "invented/alpha", head: head, kind: kind, state: state, detail: "", run: "", at: .init(secondsSinceUnixEpoch: at))
    }

    static func lint(_ tool: Census.Lint.Tool, _ findings: Cardinal) -> Census.Lint {
        .init(repository: "invented/alpha", head: head, tool: tool, findings: findings, run: "", at: .init(secondsSinceUnixEpoch: 1))
    }

    static var clean: [Census.Lint] { Census.Lint.Tool.allCases.map { lint($0, 0) } }

    static var gates: [Census.Check.Kind] { Census.Check.Kind.allCases.filter(\.isGate) }

    @Test func `a clean head whose gates hold at an older head is a candidate for each of them`() {
        let candidacy = Census.Candidacy(repository: "invented/alpha", head: Self.head, checks: Self.gates.map { Self.check($0, .green) }, lint: Self.clean)
        #expect(candidacy.refused == [])
        #expect(candidacy.stale == Self.gates)
        #expect(candidacy.isCandidate)
    }

    @Test func `a gate that holds at the head is current, and a head with every gate current is no candidate`() {
        var checks = Self.gates.map { Self.check($0, .green) }
        checks += [Self.check(.linux, .green, head: Self.head, at: 2), Self.check(.macos, .notrun, head: Self.head, at: 3)]
        let candidacy = Census.Candidacy(repository: "invented/alpha", head: Self.head, checks: checks, lint: Self.clean)
        #expect(candidacy.stale == Self.gates.filter { $0 != .linux })
        let current = Census.Candidacy(repository: "invented/alpha", head: Self.head, checks: Self.gates.map { Self.check($0, .green, head: Self.head) }, lint: Self.clean)
        #expect(current.stale == [])
        #expect(!current.isCandidate)
    }

    @Test func `lint findings, a lint not measured, a red verdict or a gate never checked refuse it`() {
        let green = Self.gates.map { Self.check($0, .green) }
        let linted = Census.Candidacy(repository: "invented/alpha", head: Self.head, checks: green, lint: [Self.lint(.swiftLinter, 2), Self.lint(.swiftlint, 0)])
        #expect(linted.refused == ["lint: swift-format not measured", "lint: 2 findings"])
        #expect(!linted.isCandidate)
        var checks = green.filter { $0.kind != .windows && $0.kind != .validate }
        checks += [Self.check(.macos, .red, at: 2), Self.check(.validate, .excepted), Self.check(.linux, .red, head: Self.head, at: 2)]
        let red = Census.Candidacy(repository: "invented/alpha", head: Self.head, checks: checks, lint: Self.clean)
        #expect(red.refused == ["linux: red", "macos: red at an older head", "windows: no check", "validate: excepted at an older head"])
        #expect(!red.isCandidate)
        #expect(Census.Candidacy(repository: "invented/alpha", head: nil, checks: green, lint: []).refused == ["no head read"])
    }
}
