import Package
import Tagged

extension Census.Burden.Graph {
    struct Resolution {
        var resolved: Swift.Set<Swift.String> = []
        var enabled: [Census.Package.ID: Swift.Set<Swift.String>] = [:]
    }
}
