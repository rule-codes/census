#if Store && Rules
    import Cardinal
    public import Census

    extension Census.Tally {
        /// What a store holds after it ingested `reading` alone: of the declarations, the public ones.
        public init(_ reading: Census.Run.Reading) {
            var packages = 0
            var dependencies = 0
            var products = 0
            var targets = 0
            var declarations = 0
            var traits = 0
            var requirements = 0
            var imports = 0
            var failures = 0
            for facts in reading.revisions {
                packages += facts.packages.count
                dependencies += facts.dependencies.count
                products += facts.products.count
                targets += facts.targets.count
                declarations += facts.declarations.filter { $0.access == .public }.count
                traits += facts.traits.count
                requirements += facts.requirements.count
                imports += facts.imports.count
                failures += facts.failures.count
            }
            self.init(
                revisions: Cardinal(UInt(reading.revisions.count)),
                packages: Cardinal(UInt(packages)),
                dependencies: Cardinal(UInt(dependencies)),
                products: Cardinal(UInt(products)),
                targets: Cardinal(UInt(targets)),
                declarations: Cardinal(UInt(declarations)),
                traits: Cardinal(UInt(traits)),
                requirements: Cardinal(UInt(requirements)),
                imports: Cardinal(UInt(imports)),
                failures: Cardinal(UInt(failures))
            )
        }
    }
#endif
