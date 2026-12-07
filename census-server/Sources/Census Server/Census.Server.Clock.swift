public import Census
import ISO_9945_Kernel_Time
public import Time

extension Census.Server {
    /// The clock a command reads. The root reads none: a run's instant is handed to it from here.
    public enum Clock {}
}

extension Census.Server.Clock {
    /// Now, to the second.
    public static func now() -> Time.Instant {
        .init(secondsSinceUnixEpoch: Time.Instant.realtime().seconds)
    }
}
