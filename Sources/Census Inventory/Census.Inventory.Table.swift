#if Inventory
    public import Census
    import Tagged

    extension Census.Inventory {
        public enum Table: Swift.String, CaseIterable, Hashable, Sendable {
            case repositories
            case packages
            case packageDependencies = "package_dependencies"
            case products
            case targets
            case types
            case traits
            case requirements = "target_dependencies"
            case imports
            case extensions
            case members
            case locks
            case memberUses = "member_uses"
            case references
            case resolvedReferences = "resolved_references"
            case unresolvedReferences = "unresolved_references"
            case failures
        }
    }
#endif
