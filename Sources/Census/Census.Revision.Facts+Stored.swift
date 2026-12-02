extension Census.Revision.Facts {
    /// What a store keeps of `facts`: everything but its extensions, its member uses, its written references, and
    /// the declarations and members that are not public. A store that ingests this stores what it stores of `facts`,
    /// and a document of it is a fraction of the size.
    public static func stored(of facts: Self) -> Self {
        var stored = facts
        stored.declarations.removeAll { $0.access != .public }
        stored.members.removeAll { $0.access != .public }
        stored.extensions = []
        stored.uses = []
        stored.references = []
        return stored
    }
}
