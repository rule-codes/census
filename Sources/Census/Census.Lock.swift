public import Package
public import Path
public import Tagged
public import Text

extension Census {
    // UNFROZEN: A record of fields still being designed.
    public struct Lock: Hashable, Sendable {
        public let package: Census.Package.ID
        public let target: Package::Package.Target.Name
        public let owner: Census.Declaration.Path
        public let name: String
        public let type: String
        public let reason: String
        public let file: Path
        public let line: Text.Line.Number

        public init(
            package: Census.Package.ID,
            target: Package::Package.Target.Name,
            owner: Census.Declaration.Path,
            name: String,
            type: String,
            reason: String = "",
            file: Path,
            line: Text.Line.Number = 1
        ) {
            self.package = package
            self.target = target
            self.owner = owner
            self.name = name
            self.type = type
            self.reason = reason
            self.file = file
            self.line = line
        }
    }
}

extension Census.Lock {
    static let modules: Set<String> = ["Synchronization", "Swift", "Foundation", "Dispatch", "os", "Darwin", "Glibc", "Musl", "WinSDK"]

    static let fleet = [
        "Lock", "Lock.Spin", "Mutex", "Async.Mutex", "Kernel.Thread.Mutex", "Kernel.Thread.Condition",
        "Thread.Executor.Wait.Condvar",
    ]

    static let system: Set<String> = [
        "NSLock", "NSRecursiveLock", "NSCondition", "NSConditionLock", "NSDistributedLock", "DispatchSemaphore",
        "OSAllocatedUnfairLock", "OSSpinLock", "os_unfair_lock", "os_unfair_lock_s", "pthread_mutex_t", "pthread_rwlock_t",
        "pthread_cond_t", "SRWLOCK", "CRITICAL_SECTION", "CONDITION_VARIABLE",
    ]

    public static func type(written chain: [String], permits: String? = nil) -> String? {
        var chain = chain
        if chain.count > 1, let first = chain.first, modules.contains(first) { chain.removeFirst() }
        let text = chain.joined(separator: ".")
        if system.contains(text) || fleet.contains(text) { return text }
        if text == "Async.Semaphore" || text == "Semaphore" { return permits == "1" ? "Async.Semaphore" : nil }
        if chain.starts(with: ["Synchronizer", "Blocking"]) { return text }
        if text == "Condvar" { return "Thread.Executor.Wait.Condvar" }
        guard chain.count > 1 else { return nil }
        return fleet.first { $0.hasSuffix("." + text) }
    }
}
