public import Tagged

extension Census.Revision {
    /// A stored revision's number, counted up from 1 in the order revisions were stored.
    public typealias ID = Tagged<Census.Revision, Int>
}
