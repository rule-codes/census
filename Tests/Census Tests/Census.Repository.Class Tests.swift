import Census
import GitHub_Standard
import SPM_Standard
import Tagged
import Testing
import Text
import Version

@Suite struct `Census.Repository.Class Tests` {
    @Test(arguments: Census.Repository.Class.Name.allCases.filter { $0 != .preInstitute })
    func `a class is named by one word, and has no destination`(_ name: Census.Repository.Class.Name) throws {
        let stated = try #require(Census.Repository.Class(name))
        #expect(Census.Repository.Class.Name(stated) == name)
        #expect(stated.destination == nil)
        #expect(Census.Repository.Class(name, destination: "swift-atoms") == nil)
    }

    @Test func `pre-institute is stated with its destination, and only with it`() {
        #expect(Census.Repository.Class(.preInstitute, destination: "swift-atoms") == .preInstitute(destination: "swift-atoms"))
        #expect(Census.Repository.Class(.preInstitute, destination: "swift-atoms")?.destination == "swift-atoms")
        #expect(Census.Repository.Class(.preInstitute) == nil)
    }

    @Test func `the four layers ascend, and the control organization is in none`() {
        #expect(Census.Layer.ascending == [.atoms, .molecules, .standards, .compositions])
        #expect(Census.Layer.allCases.filter { !Census.Layer.ascending.contains($0) } == [.control])
    }
}
