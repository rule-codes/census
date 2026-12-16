public import Cardinal
public import GitHub
public import Interface

extension Census {
    // UNFROZEN: A witness of the pages; gains a field for each new page.
    @Interface(inputConformances: ["Swift.Equatable", "Swift.Sendable"])
    public struct Pages: Pages.Interface, Sendable {
        public protocol Interface {
            func worklist(
                run: Census.Run.ID?,
                repository: Census.Repository.ID?
            ) async throws(Census.Absence) -> Census.Worklist
            func findings(run: Census.Run.ID?, rule: Census.Rule?) async throws(Census.Absence) -> [Census.Finding]
            func runs() async throws(Census.Absence) -> [Census.Run]
            func checks(
                repository: Census.Repository.ID?,
                kind: Census.Check.Kind?,
                state: Census.Check.State?
            ) async throws(Census.Absence) -> [Census.Check]
            func lint(repository: Census.Repository.ID?, tool: Census.Lint.Tool?) async throws(Census.Absence) -> [Census.Lint]
            func rules(
                repository: Census.Repository.ID?,
                tool: Census.Lint.Tool?,
                rule: Swift.String?
            ) async throws(Census.Absence) -> Census.Lint.Rules
            func sweeps(kind: Census.Check.Kind?, sweep: Census.Sweep.ID?, limit: Cardinal?) async throws(Census.Absence) -> Census.Sweeps
            func plans() async throws(Census.Absence) -> [Census.Sweep.Plan]
            func harness(repository: Census.Repository.ID?, tool: Swift.String?) async throws(Census.Absence) -> [Census.Harness.Result]
            func loosenings(repository: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Loosening]
            func traits(run: Census.Run.ID?, repository: Census.Repository.ID) async throws(Census.Absence) -> [Census.Traits.Derived]
            func burden(run: Census.Run.ID?, repository: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Burden]
            func counts(repository: Census.Repository.ID?) async throws(Census.Absence) -> Census.Allocations
            func ready(repository: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Readiness]
            func results(repository: Census.Repository.ID, kind: Census.Check.Kind?, limit: Cardinal?) async throws(Census.Absence) -> [Census.Result]
            func days(repository: Census.Repository.ID, kind: Census.Check.Kind?) async throws(Census.Absence) -> [Census.Result.Day]
            func catalogue(stated: Census.Repository.Class?, name: Swift.String?) async throws(Census.Absence) -> Census.Catalogue
            func entry(repository: Census.Repository.ID) async throws(Census.Absence) -> Census.Catalogue.Entry
            func status() async throws(Census.Absence) -> Census.Status
            func placement(owner: GitHub.Owner.Login?, repository: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Placement]
            func thinning(run: Census.Run.ID?, repository: Census.Repository.ID?) async throws(Census.Absence) -> Census.Thinning
            func shapes(run: Census.Run.ID?, repository: Census.Repository.ID?) async throws(Census.Absence) -> Census.Shape.Report
            func locks(run: Census.Run.ID?, repository: Census.Repository.ID?) async throws(Census.Absence) -> Census.Lock.Report
            func namesakes(run: Census.Run.ID?, atom: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Namesake]
            func settled(run: Census.Run.ID?, repository: Census.Repository.ID?) async throws(Census.Absence) -> [Census.Settled]
            func roles(run: Census.Run.ID?, role: Swift.String?) async throws(Census.Absence) -> [Census.Role]
            func symbols(repository: Census.Repository.ID) async throws(Census.Absence) -> Census.Interface
            func coverage(repository: Census.Repository.ID) async throws(Census.Absence) -> Census.Coverage
            func conformances(repository: Census.Repository.ID) async throws(Census.Absence) -> Census.Conformances
            func unused(repository: Census.Repository.ID) async throws(Census.Absence) -> Census.Unused
        }
    }
}
