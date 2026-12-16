import Census
import Package
import Tagged
import Testing

@Suite struct `Census.Burden Tests` {
    static func located(_ package: Census.Package.ID, takes identity: Swift.String, asking traits: [Swift.String] = ["default"]) -> Census.Traits.Located {
        .init(
            .init(package: package, identity: .init(identity), location: "https://github.com/stack/\(identity).git", traits: traits),
            from: .init("stack/\(identity)")
        )
    }

    static func takes(
        _ package: Census.Package.ID,
        _ target: Swift.String,
        _ product: Swift.String,
        from provider: Swift.String,
        when traits: [Swift.String] = []
    )
        -> Census.Requirement
    {
        .init(package: package, target: .init(target), name: product, provider: .init(provider), traits: traits)
    }

    static func library(_ package: Census.Package.ID, _ names: [Swift.String]) -> ([Census.Target], [Census.Product]) {
        (
            names.map { .init(package: package, name: .init($0), path: nil) },
            names.map { .init(package: package, name: .init($0), targets: [.init($0)]) }
        )
    }

    static var traits: Census.Traits {
        let (async, dictionary, hashTable, clock): (Census.Package.ID, Census.Package.ID, Census.Package.ID, Census.Package.ID) = (
            "stack/async", "stack/dictionary", "stack/hash-table", "stack/clock"
        )
        let (json, cache, pool): (Census.Package.ID, Census.Package.ID, Census.Package.ID) = ("stack/json", "stack/cache", "stack/pool")
        let parts = [
            library(async, ["Async", "Async Broadcast", "Async Stream"]), library(dictionary, ["Dictionary"]),
            library(hashTable, ["Hash Table"]), library(clock, ["Clock"]), library(json, ["JSON"]), library(cache, ["Cache"]),
            library(pool, ["Pool"]),
        ]
        return Census.Traits(
            dependencies: [
                located(async, takes: "dictionary"), located(async, takes: "clock"), located(dictionary, takes: "hash-table"),
                located(json, takes: "async"), located(cache, takes: "async"), located(pool, takes: "async", asking: ["Clock"]),
            ],
            requirements: [
                takes(async, "Async Broadcast", "Dictionary", from: "dictionary"),
                takes(async, "Async Stream", "Clock", from: "clock", when: ["Clock"]),
                takes(dictionary, "Dictionary", "Hash Table", from: "hash-table"),
                takes(json, "JSON", "Async", from: "async"),
                takes(cache, "Cache", "Async Broadcast", from: "async"),
                takes(pool, "Pool", "Async", from: "async"),
            ],
            targets: parts.flatMap(\.0),
            products: parts.flatMap(\.1),
            traits: [.init(package: async, name: "Clock")],
            exports: []
        )
    }

    static var burden: Census.Burden? { traits.burden(of: "stack/async") }

    static func user(_ name: Census.Package.ID) -> Census.Burden.User? {
        burden?.users.first { $0.package == name }
    }

    @Test func `each dependency names the targets and products that take it and the traits behind them`() {
        #expect(
            Self.burden?.dependencies == [
                .init(name: "stack/dictionary", targets: ["Async Broadcast"], products: ["Async Broadcast"], traits: []),
                .init(name: "stack/clock", targets: ["Async Stream"], products: ["Async Stream"], traits: ["Clock"]),
            ]
        )
    }

    @Test func `a user that takes no kind resolves the kind's packages and builds none, and a trait keeps one away`() {
        let json = Self.user("stack/json")
        #expect(json?.products == ["Async"])
        #expect(json?.unbuilt == ["stack/dictionary"])
        #expect(json?.resolved == ["stack/dictionary", "stack/hash-table"])
        #expect(json?.kept == ["stack/clock"])
    }

    @Test func `a user that takes the kind builds what it resolves`() {
        let cache = Self.user("stack/cache")
        #expect(cache?.built == ["stack/dictionary"])
        #expect(cache?.unbuilt == [])
        #expect(cache?.resolved == [])
        #expect(cache?.kept == ["stack/clock"])
    }

    @Test func `a trait a user turns on without taking its kind resolves what it keeps away from others`() {
        let pool = Self.user("stack/pool")
        #expect(pool?.traits == ["Clock"])
        #expect(pool?.unbuilt == ["stack/clock", "stack/dictionary"])
        #expect(pool?.resolved == ["stack/clock", "stack/dictionary", "stack/hash-table"])
        #expect(pool?.kept == [])
        #expect(Self.burden?.resolved == 5)
    }

    @Test func `every library some package takes has a burden`() {
        #expect(Self.traits.burdens.map(\.package) == ["stack/async", "stack/clock", "stack/dictionary", "stack/hash-table"])
    }

    static func io(lockedBy user: [Census.Traits.Located], _ requirements: [Census.Requirement], lock target: Swift.String = "IO Lock") -> Census.Traits {
        let (io, lock, app): (Census.Package.ID, Census.Package.ID, Census.Package.ID) = ("stack/io", "stack/lock", "stack/app")
        let parts = [library(io, ["IO", target]), library(lock, ["Lock"]), library(app, ["App"])]
        return Census.Traits(
            dependencies: [located(io, takes: "lock"), located(app, takes: "io")] + user,
            requirements: [
                Self.takes(io, target, "Lock", from: "lock"), Self.takes(io, "\(target) Tests", "Lock", from: "lock"),
                Self.takes(app, "App", "IO", from: "io"),
            ] + requirements,
            targets: parts.flatMap(\.0),
            products: parts.flatMap(\.1),
            traits: [],
            exports: []
        )
    }

    @Test func `a partial dependency behind no trait is found where a trait keeps packages from a user, named by what its target adds`() {
        #expect(
            Self.traits.findings(of: .untraitedPartialDependency) == [
                .init(
                    rule: .untraitedPartialDependency,
                    package: "stack/async",
                    detail: "stack/dictionary for Async Broadcast: a trait Broadcast keeps 2 packages from stack/json"
                )
            ]
        )
        #expect(
            Self.io(lockedBy: [], []).findings(of: .untraitedPartialDependency) == [
                .init(rule: .untraitedPartialDependency, package: "stack/io", detail: "stack/lock for IO Lock, IO Lock Tests: a trait Lock keeps 1 package from stack/app")
            ]
        )
    }

    @Test func `a gated target whose name does not start with the primary target's gives no name`() {
        #expect(
            Self.io(lockedBy: [], [], lock: "Locking").findings(of: .untraitedPartialDependency).map(\.detail) == [
                "stack/lock for Locking, Locking Tests: a trait keeps 1 package from stack/app"
            ]
        )
    }

    @Test func `a partial dependency every user builds anyway is not found: a trait would keep 0 packages away`() {
        let traits = Self.io(lockedBy: [Self.located("stack/app", takes: "lock")], [Self.takes("stack/app", "App", "Lock", from: "lock")])
        #expect(traits.findings(of: .untraitedPartialDependency) == [])
    }
}
