#if Reader && Store && Rules
    import Census
    import GitHub
    import Package_Manager_Model
    import Tagged
    import Testing
    import Text
    import Version

    @testable import Census_Reader

    @Suite struct `Census.Revision.Metadata+YAML Tests` {
        @Test func `a control organization names whose repositories census places, organizations and accounts apart`() throws {
            let text = "class: control\nplaces:\n  organizations:\n    - invented\n    - other\n  accounts:\n    - someone\n"
            #expect(try Census.Placement.Owners(yaml: text) == .init(organizations: ["invented", "other"], accounts: ["someone"]))
            #expect(try Census.Placement.Owners(yaml: "class: control\n") == .init(organizations: [], accounts: []))
            #expect(throws: Census.Reader.Error.self) { try Census.Placement.Owners(yaml: "places: [invented]") }
            #expect(throws: Census.Reader.Error.self) { try Census.Placement.Owners(yaml: "places: {members: [invented]}") }
        }

        @Test(arguments: Census.Repository.Class.allCases)
        func `a repository states its class`(_ stated: Census.Repository.Class) {
            #expect(Census.Revision.Metadata(yaml: "{class: \(stated.rawValue)}") == .init(class: stated))
        }

        @Test func `a pre-rule.codes library is stated with the word pre-institute, and a destination beside it decides nothing`() {
            #expect(Census.Revision.Metadata(yaml: "{class: pre-institute}") == .init(class: .preRuleCodes))
            #expect(Census.Revision.Metadata(yaml: "{class: pre-institute, destination: rule-codes}") == .init(class: .preRuleCodes))
        }

        @Test func `a metadata that states only the retired layer reads as the class it maps to, until every metadata states its class`() {
            #expect(Census.Revision.Metadata(yaml: "{layer: atoms}") == .init(class: .atom))
            #expect(Census.Revision.Metadata(yaml: "{layer: molecules}") == .init(class: .atom))
            #expect(Census.Revision.Metadata(yaml: "layer: standards\n") == .init(class: .standard))
            #expect(Census.Revision.Metadata(yaml: "{layer: compositions}") == .init(class: .composition))
            #expect(Census.Revision.Metadata(yaml: "{layer: control}") == .init(class: .control))
            #expect(Census.Revision.Metadata(yaml: "{layer: fork}") == .init(class: .fork))
        }

        @Test func `a class goes before a layer stated beside it`() {
            #expect(Census.Revision.Metadata(yaml: "{layer: compositions, class: extensions}") == .init(class: .extensions))
            #expect(Census.Revision.Metadata(yaml: "{layer: compositions, class: pre-institute}") == .init(class: .preRuleCodes))
            #expect(Census.Revision.Metadata(yaml: "{layer: nucleons, class: atom}") == .init(class: .atom))
        }

        @Test func `metadata without a class states nothing, whatever else it holds`() {
            #expect(Census.Revision.Metadata(yaml: #"{description: "invented", topics: [alpha, beta]}"#) == .init())
            #expect(Census.Revision.Metadata(yaml: "{}") == .init())
            #expect(Census.Revision.Metadata(yaml: "{governs: [rule-codes]}") == .init())
        }

        @Test(arguments: ["{layer: nucleons}", "{class: library}", "{class: library-ish}", "{class: [product]}", "[layer, atoms]", "{class: atom"])
        func `metadata that is not what it should be is unread, with why, and states nothing`(_ text: String) {
            let metadata = Census.Revision.Metadata(yaml: text)
            #expect(metadata.unread != nil)
            #expect(metadata.class == nil)
        }

        /// Every `.github/metadata.yaml` of the fleet is block style.
        @Test func `block style is read as flow style is`() {
            #expect(Census.Revision.Metadata(yaml: "class: product\n") == .init(class: .product))
            let text = """
                # invented
                description: "An invented package"
                topics:
                  - alpha
                  - beta
                class: atom
                platforms:
                  linux: false

                """
            #expect(Census.Revision.Metadata(yaml: text) == .init(class: .atom))
        }
    }
#endif
