#if HTML
    public import Census
    public import Time

    extension Census {
        public enum HTML {}
    }

    extension Census.HTML {
        public static func moment(_ instant: Time.Instant) -> Swift.String {
            let seconds = Swift.Int64(instant.seconds)
            let day = Census.Result.Day.day(seconds)
            let within = Swift.Int(seconds - Swift.Int64(day.underlying) * 86_400)
            func two(_ value: Swift.Int) -> Swift.String { value < 10 ? "0\(value)" : "\(value)" }
            return Census.Result.Day.date(day) + " " + two(within / 3_600) + ":" + two(within % 3_600 / 60) + " UTC"
        }
    }
#endif
