public import Cardinal
public import Tagged

extension Census.Result {
    /// What the sweeps of one kind found of one repository on one day (UTC): how many results, how many green and
    /// red, and the median and longest of their test seconds. Kept 90 days, after the results are gone.
    public struct Day: Hashable, Sendable {
        public let repository: Census.Repository.ID
        public let kind: Census.Check.Kind
        /// The day, counted in days since 1 January 1970.
        public let day: Number
        public let sweeps: Cardinal
        public let green: Cardinal
        public let red: Cardinal
        /// The median and the longest of the results' test seconds.
        public let median: Cardinal?
        public let longest: Cardinal?

        public init(
            repository: Census.Repository.ID,
            kind: Census.Check.Kind,
            day: Number,
            sweeps: Cardinal,
            green: Cardinal,
            red: Cardinal,
            median: Cardinal?,
            longest: Cardinal?
        ) {
            self.repository = repository
            self.kind = kind
            self.day = day
            self.sweeps = sweeps
            self.green = green
            self.red = red
            self.median = median
            self.longest = longest
        }
    }
}

extension Census.Result.Day {
    /// The summary of `results`, all of one repository, kind and day; none when there are none.
    public init?(_ results: [Census.Result], day: Number) {
        guard let first = results.first else { return nil }
        let seconds = results.compactMap(\.testSeconds).sorted()
        self.init(
            repository: first.repository,
            kind: first.kind,
            day: day,
            sweeps: Cardinal(UInt(results.count)),
            green: Cardinal(UInt(results.count { $0.state == .green })),
            red: Cardinal(UInt(results.count { $0.state == .red })),
            median: seconds.dropLast(seconds.count / 2).last,
            longest: seconds.last
        )
    }

    /// `day`, counted in days since 1 January 1970, as `YYYY-MM-DD` in the proleptic Gregorian calendar.
    public static func date(_ day: Number) -> String {
        let z = day.underlying + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        let y = yoe + era * 400 + (m <= 2 ? 1 : 0)
        func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        return "\(y)-\(two(m))-\(two(d))"
    }

    /// The day `seconds` since 1970 fall on, in UTC.
    public static func day(_ seconds: Int64) -> Number {
        Number(Int(seconds >= 0 ? seconds / 86_400 : (seconds - 86_399) / 86_400))
    }
}

extension Census.Result.Day {
    /// A day, counted in days since 1 January 1970.
    public typealias Number = Tagged<Census.Result.Day, Int>
}
