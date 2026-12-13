public import Package
public import Tagged

extension Package::Package.Concept {
    public init(_ repository: Census.Repository.ID) {
        let name = repository.underlying.split(separator: "/").last.map(String.init) ?? repository.underlying
        self.init(Package::Package.Name(name))
    }
}
