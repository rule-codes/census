import Cardinal
import Git
import Tagged
import Time

extension Census {
    /// What the sweeps' results say is wrong with a repository on one kind of build, beside what the fleet rules find
    /// in a run (census#8): each is an item of the work list.
    public enum Signal: String, CaseIterable, Hashable, Sendable {
        /// Its latest result is red, or not built because a dependency does not compile.
        case red
        /// Its latest result is red because its tests did not end in time.
        case timeout
        /// Its latest green result's tests took longer than ``Census/Signal/limit`` seconds.
        case budget = "test budget"
        /// Its latest green result's tests took at least ``Census/Signal/factor`` times the median of its green
        /// results of the ``Census/Signal/window`` before it, and at least ``Census/Signal/floor`` seconds more.
        case slowdown
        /// One of its heads has both a green result and a red one from a failing test or a test that did not end,
        /// within the results kept.
        case occasional = "now and then"
    }
}

extension Census.Signal: CustomStringConvertible {
    public var description: String { rawValue }
}

extension Census.Signal {
    /// The seconds a repository's tests may take: the architecture's limit. A time from a composed run is a signal,
    /// not the measure of record.
    public static let limit: Int = 10
    /// How many times its usual test time a slowdown takes.
    public static let factor: Int = 2
    /// How many seconds more than its usual test time a slowdown takes, so that noise in short runs is no slowdown.
    public static let floor: Int = 30
    /// The seconds before the latest result whose green results make the usual test time: seven days.
    public static let window: Int64 = 7 * 24 * 60 * 60
}

extension Census.Signal {
    /// The signals of `results`, the results kept of one repository on one kind of build, in any order. The latest
    /// result says whether it is red, timed out, over its budget or slower; all of them whether a head failed now and
    /// then. A result that is not run says nothing.
    public static func found(in results: [Census.Result]) -> [Found] {
        let ordered = results.filter { $0.state != .notrun }.sorted { $0.at < $1.at }
        guard let latest = ordered.last else { return [] }
        let repository = latest.repository
        let kind = latest.kind
        var found: [Found] = []
        func say(_ signal: Census.Signal, _ detail: String) {
            found.append(.init(signal: signal, repository: repository, kind: kind, detail: detail))
        }
        switch latest.state {
        case .red where latest.reason == .timeout:
            say(.timeout, latest.detail)

        case .red, .notbuilt:
            say(.red, latest.detail)

        case .green:
            let seconds = latest.testSeconds.map { Int(clamping: $0) }
            if let seconds, seconds > limit {
                say(.budget, "its tests took \(seconds) s, over the budget of \(limit) s")
            }
            let since = latest.at.seconds - window
            let usual = ordered.dropLast()
                .filter { $0.state == .green && $0.at.seconds >= since }
                .compactMap { $0.testSeconds.map { Int(clamping: $0) } }
                .sorted()
            if let seconds, !usual.isEmpty {
                let median = usual[usual.count / 2]
                if seconds >= median * factor, seconds >= median + floor {
                    say(.slowdown, "its tests took \(seconds) s, where they took \(median) s in the seven days before")
                }
            }

        case .excepted, .notrun:
            break
        }
        var greens: Set<Git.Object.ID> = []
        var reds: Set<Git.Object.ID> = []
        for result in ordered {
            if result.state == .green { greens.insert(result.head) }
            if result.state == .red, result.reason == .test || result.reason == .timeout { reds.insert(result.head) }
        }
        let both = greens.intersection(reds)
        if !both.isEmpty {
            let heads = both.map { Swift.String($0.description.prefix(7)) }.sorted().joined(separator: ", ")
            say(.occasional, "head \(heads) was both green and red: a test fails now and then")
        }
        return found
    }
}
