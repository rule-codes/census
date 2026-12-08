import Census
import Testing

@Suite struct `Census.Repository.Class Tests` {
    @Test(arguments: Census.Repository.Class.allCases)
    func `a class is named by one word`(_ stated: Census.Repository.Class) {
        #expect(Census.Repository.Class(rawValue: stated.description) == stated)
    }

    @Test func `the libraries are the classes a library states, and no word says where one sits`() {
        #expect(Census.Repository.Class.libraries == [.atom, .standard, .composition, .extensions, .preRuleCodes])
        #expect(Census.Repository.Class(rawValue: "library") == nil)
        #expect(Census.Repository.Class.preRuleCodes.description == "pre-institute")
    }
}
