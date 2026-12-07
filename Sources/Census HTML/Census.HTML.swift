#if HTML
    public import Census
    public import Time

    extension Census {
        /// The census's pages as HTML: each view draws one answer of ``Census/Pages`` and nothing else.
        public enum HTML {}
    }

    extension Census.HTML {
        /// `instant` as a page shows it: its day and its minute in UTC, such as `2026-12-07 14:05 UTC`.
        public static func moment(_ instant: Time.Instant) -> Swift.String {
            let seconds = Swift.Int64(instant.seconds)
            let day = Census.Result.Day.day(seconds)
            let within = Swift.Int(seconds - Swift.Int64(day.underlying) * 86_400)
            func two(_ value: Swift.Int) -> Swift.String { value < 10 ? "0\(value)" : "\(value)" }
            return Census.Result.Day.date(day) + " " + two(within / 3_600) + ":" + two(within % 3_600 / 60) + " UTC"
        }
    }
#endif
