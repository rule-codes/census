import Cardinal
import Census
import Git
import GitHub
import Testing
import Time

@Suite struct `Census.Exception Tests` {
    static let head = Git.Object.ID(rawValue: Swift.String(repeating: "a", count: 40))!
    static let older = Git.Object.ID(rawValue: Swift.String(repeating: "b", count: 40))!
    static let issue = Census.Exception.Issue("invented/alpha#7")!

    static func check(_ kind: Census.Check.Kind, _ state: Census.Check.State, head: Git.Object.ID = head) -> Census.Check {
        .init(repository: "invented/alpha", head: head, kind: kind, state: state, detail: "", run: "", at: .init(secondsSinceUnixEpoch: 1))
    }

    static var clean: [Census.Lint] {
        Census.Lint.Tool.allCases.map {
            .init(repository: "invented/alpha", head: head, tool: $0, findings: 0, run: "", at: .init(secondsSinceUnixEpoch: 1))
        }
    }

    static func checks(windows state: Census.Check.State, head: Git.Object.ID = head) -> [Census.Check] {
        Census.Check.Kind.allCases.map { check($0, $0 == .windows ? state : .green, head: head) }
    }

    static func held(_ state: GitHub.Issue.State?, kind: Census.Check.Kind = .windows) -> Census.Exception.Held {
        .init(
            repository: "Invented/Alpha",
            exception: .init(kind: kind, issue: issue, who: "cloud-1427", at: .init(secondsSinceUnixEpoch: 1)),
            state: state
        )
    }

    @Test func `an issue is written owner/name#number`() {
        #expect(Self.issue.repository == GitHub.Repository.Slug(owner: "invented", name: "alpha"))
        #expect(Self.issue.number.underlying == 7)
        #expect(Self.issue.description == "invented/alpha#7")
        for text in ["invented/alpha", "invented/alpha#", "invented/alpha#0", "invented#7", "invented/alpha#x"] {
            #expect(Census.Exception.Issue(text) == nil)
        }
    }

    @Test(arguments: [Census.Check.State.empty, .offplatform])
    func `a check with nothing to judge or off its platform is ready and is not counted as excepted`(state: Census.Check.State) {
        let readiness = Census.Readiness(repository: "invented/alpha", head: Self.head, checks: Self.checks(windows: state), lint: Self.clean)
        #expect(readiness.missing == [])
        #expect(readiness.isReady)
        #expect(state.isVerdict)
        let candidacy = Census.Candidacy(repository: "invented/alpha", head: Self.head, checks: Self.checks(windows: state, head: Self.older), lint: Self.clean)
        #expect(candidacy.refused == [])
        #expect(candidacy.stale.contains(.windows))
        let status = Census.Status(packages: 1, checks: Self.checks(windows: state), work: 0)
        let windows = status.platforms.first { $0.kind == .windows }
        #expect(windows?.excepted == 0)
        #expect(windows?.unexcepted == 0)
        #expect(windows?.empty == (state == .empty ? 1 : 0))
        #expect(windows?.offplatform == (state == .offplatform ? 1 : 0))
    }

    @Test func `an excepted check with an exception whose issue is open is ready and lists its issue`() {
        let exceptions = [Self.held(.open)]
        let readiness = Census.Readiness(
            repository: "invented/alpha",
            head: Self.head,
            checks: Self.checks(windows: .excepted),
            lint: Self.clean,
            exceptions: exceptions
        )
        #expect(readiness.missing == [])
        #expect(readiness.isReady)
        #expect(readiness.exceptions.map(\.exception.issue) == [Self.issue])
        let candidacy = Census.Candidacy(
            repository: "invented/alpha",
            head: Self.head,
            checks: Self.checks(windows: .excepted, head: Self.older),
            lint: Self.clean,
            exceptions: exceptions
        )
        #expect(candidacy.refused == [])
        let status = Census.Status(packages: 1, checks: Self.checks(windows: .excepted), exceptions: exceptions, work: 0)
        let windows = status.platforms.first { $0.kind == .windows }
        #expect(windows?.excepted == 1)
        #expect(windows?.unexcepted == 0)
        #expect(status.exceptions == exceptions)
    }

    @Test(arguments: [nil, GitHub.Issue.State.closed])
    func `an excepted check without an exception whose issue is open is not ready`(state: GitHub.Issue.State?) {
        for exceptions in [[], [Self.held(state)], [Self.held(.open, kind: .linux)]] {
            let readiness = Census.Readiness(
                repository: "invented/alpha",
                head: Self.head,
                checks: Self.checks(windows: .excepted),
                lint: Self.clean,
                exceptions: exceptions
            )
            #expect(readiness.missing == ["windows: exception without an open issue"])
            #expect(!readiness.isReady)
            let candidacy = Census.Candidacy(
                repository: "invented/alpha",
                head: Self.head,
                checks: Self.checks(windows: .excepted, head: Self.older),
                lint: Self.clean,
                exceptions: exceptions
            )
            #expect(candidacy.refused == ["windows: exception without an open issue at an older head"])
            let status = Census.Status(packages: 1, checks: Self.checks(windows: .excepted), exceptions: exceptions, work: 0)
            #expect(status.platforms.first { $0.kind == .windows }?.unexcepted == 1)
        }
    }
}
