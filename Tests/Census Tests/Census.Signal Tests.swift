import Cardinal
import Census
import Git
import Testing
import Time

@Suite struct `Census.Signal Tests` {
    static let day: Int64 = 24 * 60 * 60

    static func result(
        _ state: Census.Check.State,
        head: Character = "a",
        day: Int64,
        detail: String = "",
        seconds: Cardinal? = nil
    ) -> Census.Result {
        .init(
            repository: "invented/alpha",
            head: Git.Object.ID(rawValue: Swift.String(repeating: head, count: 40))!,
            kind: .linux,
            state: state,
            detail: detail,
            testSeconds: seconds,
            run: "",
            at: Time.Instant(secondsSinceUnixEpoch: 1_767_225_600 + day * Self.day)
        )
    }

    @Test func `a red latest result is red, and one that timed out is a timeout`() {
        let red = Census.Signal.found(in: [Self.result(.green, day: 0), Self.result(.red, head: "b", day: 1, detail: "error: x")])
        #expect(red.map(\.signal) == [.red])
        #expect(red.first?.detail == "error: x")
        let notbuilt = Census.Signal.found(in: [Self.result(.notbuilt, day: 1, detail: "it depends on invented/beta: x")])
        #expect(notbuilt.map(\.signal) == [.red])
        let timeout = Census.Result(
            repository: "invented/alpha",
            head: Git.Object.ID(rawValue: Swift.String(repeating: "b", count: 40))!,
            kind: .linux,
            state: .red,
            reason: .timeout,
            detail: "its tests did not end",
            run: "",
            at: Time.Instant(secondsSinceUnixEpoch: 1_767_225_600)
        )
        #expect(Census.Signal.found(in: [timeout]).map(\.signal) == [.timeout])
    }

    @Test func `a green latest result is over its budget past ten seconds, and slower at twice its usual time and thirty seconds more`() {
        #expect(Census.Signal.found(in: [Self.result(.green, day: 0, seconds: 10)]).isEmpty)
        #expect(Census.Signal.found(in: [Self.result(.green, day: 0, seconds: 11)]).map(\.signal) == [.budget])
        let usual = (0..<5).map { Self.result(.green, day: Int64($0), seconds: 40) }
        let slower = Census.Signal.found(in: usual + [Self.result(.green, day: 5, seconds: 80)])
        #expect(slower.map(\.signal) == [.budget, .slowdown])
        let close = Census.Signal.found(in: usual + [Self.result(.green, day: 5, seconds: 69)])
        #expect(close.map(\.signal) == [.budget])
        let short = (0..<5).map { Self.result(.green, day: Int64($0), seconds: 2) }
        #expect(Census.Signal.found(in: short + [Self.result(.green, day: 5, seconds: 8)]).isEmpty)
        let old = (0..<3).map { Self.result(.green, day: Int64($0), seconds: 2) }
        #expect(Census.Signal.found(in: old + [Self.result(.green, day: 20, seconds: 40)]).map(\.signal) == [.budget])
    }

    @Test func `the usual time of an even count of results is the upper of the two middle ones`() {
        let usual = [20, 50].enumerated().map { Self.result(.green, day: Int64($0.offset), seconds: Cardinal(UInt($0.element))) }
        #expect(Census.Signal.found(in: usual + [Self.result(.green, day: 2, seconds: 90)]).map(\.signal) == [.budget])
        #expect(Census.Signal.found(in: usual + [Self.result(.green, day: 2, seconds: 100)]).map(\.signal) == [.budget, .slowdown])
    }

    @Test func `a head with a green result and a red one from a failing test fails now and then`() {
        let failing = Census.Result(
            repository: "invented/alpha",
            head: Git.Object.ID(rawValue: Swift.String(repeating: "a", count: 40))!,
            kind: .linux,
            state: .red,
            reason: .test,
            detail: "a test failed",
            run: "",
            at: Time.Instant(secondsSinceUnixEpoch: 1_767_225_600)
        )
        let found = Census.Signal.found(in: [failing, Self.result(.green, day: 1)])
        #expect(found.map(\.signal) == [.occasional])
        #expect(found.first?.detail == "head aaaaaaa was both green and red: a test fails now and then")
        #expect(Census.Signal.found(in: [Self.result(.red, day: 0, detail: "error: x"), Self.result(.green, day: 1)]).isEmpty)
        #expect(Census.Signal.found(in: [Self.result(.notrun, day: 0)]).isEmpty)
    }
}
