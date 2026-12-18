import Census
import Package
import Tagged
import Testing

@Suite struct `Census.Traits.Unconditioned Tests` {
    static let (io, lock): (Census.Package.ID, Census.Package.ID) = ("stack/io", "stack/lock")

    static func traits(
        gates: [Swift.String: [Swift.String]],
        shipped: [Swift.String] = ["IO", "IO Lock"],
        _ requirements: [Census.Requirement]
    ) -> Census.Traits {
        let names = ["IO", "IO Lock", "IO Lock Tests"]
        return Census.Traits(
            dependencies: [`Census.Burden Tests`.located(io, takes: "lock")],
            requirements: requirements,
            targets: names.map { .init(package: io, name: .init($0), path: nil, gates: gates[$0] ?? [], reads: gates[$0] ?? []) }
                + [.init(package: lock, name: "Lock", path: nil)],
            products: shipped.map { .init(package: io, name: .init($0), targets: [.init($0)]) } + [.init(package: lock, name: "Lock", targets: ["Lock"])],
            traits: [.init(package: io, name: "Lock")],
            exports: []
        )
    }

    static func takes(_ target: Swift.String, when traits: [Swift.String] = []) -> Census.Requirement {
        `Census.Burden Tests`.takes(io, target, "Lock", from: "lock", when: traits)
    }

    @Test func `a dependency only gated targets take, taken with no condition, is found once per trait`() {
        let traits = Self.traits(gates: ["IO Lock": ["Lock"], "IO Lock Tests": ["Lock"]], [Self.takes("IO Lock"), Self.takes("IO Lock Tests")])
        #expect(
            traits.findings(of: .unconditionedTraitDependency) == [
                .init(rule: .unconditionedTraitDependency, package: "stack/io", detail: "Lock: stack/lock for IO Lock, IO Lock Tests")
            ]
        )
    }

    @Test func `a test target that takes it with no condition is found where the source target carries it`() {
        let traits = Self.traits(
            gates: ["IO Lock": ["Lock"], "IO Lock Tests": ["Lock"]],
            [Self.takes("IO Lock", when: ["Lock"]), Self.takes("IO Lock Tests")]
        )
        #expect(traits.findings(of: .unconditionedTraitDependency).map(\.detail) == ["Lock: stack/lock for IO Lock Tests"])
    }

    @Test func `a dependency every taking target takes under the trait is not found`() {
        let traits = Self.traits(
            gates: ["IO Lock": ["Lock"], "IO Lock Tests": ["Lock"]],
            [Self.takes("IO Lock", when: ["Lock"]), Self.takes("IO Lock Tests", when: ["Lock"])]
        )
        #expect(traits.findings(of: .unconditionedTraitDependency) == [])
    }

    @Test func `a dependency an ungated target also takes is not found`() {
        let traits = Self.traits(gates: ["IO Lock": ["Lock"]], [Self.takes("IO Lock"), Self.takes("IO")])
        #expect(traits.findings(of: .unconditionedTraitDependency) == [])
    }

    @Test func `a target that ships in no product and is taken only under the trait is gated by it`() {
        let within = Census.Requirement(package: Self.io, target: "IO", kind: .target, name: "IO Lock", traits: ["Lock"])
        let traits = Self.traits(gates: [:], shipped: ["IO"], [within, Self.takes("IO Lock")])
        #expect(traits.findings(of: .unconditionedTraitDependency).map(\.detail) == ["Lock: stack/lock for IO Lock"])
        let open = Census.Requirement(package: Self.io, target: "IO", kind: .target, name: "IO Lock")
        #expect(Self.traits(gates: [:], shipped: ["IO"], [open, Self.takes("IO Lock")]).findings(of: .unconditionedTraitDependency) == [])
    }
}
