#if HTML
    public import Census
    public import HTML
    import Tagged

    extension Census.HTML {
        /// The trait sets of one repository's manifests: one row per manifest and dependency, with the traits it names,
        /// what it has to name, and what it names without need.
        public struct Traits: Sendable {
            let summary: Swift.String
            let table: Table

            public init(_ traits: [Census.Traits.Derived]) {
                let missing = traits.reduce(0) { $0 + $1.required.count { !$0.isNamed } }
                let unneeded = traits.reduce(0) { $0 + $1.unneeded.count }
                summary =
                    Swift.String(traits.count) + " dependencies: " + Swift.String(missing) + " traits to name, "
                    + Swift.String(unneeded) + " named without need."
                table = Table(
                    heads: ["Package", "Dependency", "Named", "To name", "Without need"],
                    rows: traits.map { derived in
                        Row(
                            cells: [
                                derived.package.underlying, derived.dependency.identity.underlying,
                                derived.named.joined(separator: ", "),
                                derived.required.filter { !$0.isNamed }
                                    .map { "\($0.traits.joined(separator: " or ")) for \($0.product)" }
                                    .joined(separator: "; "),
                                derived.unneeded.joined(separator: ", "),
                            ],
                            link: nil
                        )
                    }
                )
            }
        }
    }

    extension Census.HTML.Traits: HTML.View {
        public var body: some HTML.View {
            HTML.p { summary }
            table
        }
    }
#endif
