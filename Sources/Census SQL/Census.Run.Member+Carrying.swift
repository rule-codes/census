public import Census
public import Tagged

extension Census.Run.Member {
    /// `member` as a member of `run`: the same revision, hosted where it was when it was read.
    public init(run: Census.Run.ID, carrying member: Self) {
        self.run = run.underlying
        revision = member.revision
        origin = member.origin
        organization = member.organization
    }
}
