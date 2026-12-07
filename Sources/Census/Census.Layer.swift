extension Census {
    /// A layer of the Institute, as a repository states its own in its metadata, or an organization states the one of
    /// its repositories in its `.github` repository's.
    public enum Layer: String, CaseIterable, Hashable, Sendable {
        case atoms
        case molecules
        case standards
        case compositions
        /// The organization of policy and tooling. It is in none of the four layers libraries live in.
        case control
    }
}

extension Census.Layer: CustomStringConvertible {
    /// The word as the metadata and an address spell it.
    public var description: String { rawValue }
}

extension Census.Layer {
    /// The four layers libraries live in, lowest first.
    public static let ascending: [Self] = [.atoms, .molecules, .standards, .compositions]

    /// Where a library of the layer stands when a dependency is judged: an edge points down or stays level. Atoms and
    /// molecules are one layer, 0, though a statement still says which of the two it is; standards are 1 and
    /// compositions 2. The control organization has no rank.
    public var rank: Int? {
        switch self {
        case .atoms, .molecules: 0
        case .standards: 1
        case .compositions: 2
        case .control: nil
        }
    }
}
