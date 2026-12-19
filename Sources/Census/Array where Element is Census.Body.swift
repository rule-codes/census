import Package
import Package_Manager_Model
import Tagged

extension Array where Element == Census.Body {
    public init(general facts: Census.Revision.Facts, resolved: [Census.Reference.Resolved], uses: Census.Body.Uses) {
        guard let held = facts.class, Census.Body.classes.contains(held) else {
            self = []
            return
        }
        let own = Set(facts.packages.map(\.id))
        let tests = Set(facts.targets.filter { $0.kind == .test }.map { Census.Revision.Exposed(package: $0.package, target: $0.name) })
        var named: [Census.Body: Set<Census.Package.ID>] = [:]
        var owned: Set<Census.Body> = []
        for reference in resolved where own.contains(reference.package) && !reference.member.isEmpty {
            let body = Census.Body(package: reference.package, target: reference.target, owner: reference.from, member: reference.member)
            if own.contains(reference.declaring.package) {
                owned.insert(body)
            } else {
                named[body, default: []].insert(reference.declaring.package)
            }
        }
        var bodies: [Census.Body] = []
        var seen: Set<Census.Body> = []
        for member in facts.members where member.hasLogic {
            guard !tests.contains(.init(package: member.package, target: member.target)) else { continue }
            let body = Census.Body(package: member.package, target: member.target, owner: member.owner, member: member.name)
            guard !owned.contains(body), seen.insert(body).inserted else { continue }
            let highest = Census.Body.Uses.highest(of: named[body] ?? [], in: uses)
            bodies.append(.init(package: body.package, target: body.target, owner: body.owner, member: body.member, highest: highest))
        }
        self = bodies
    }
}
