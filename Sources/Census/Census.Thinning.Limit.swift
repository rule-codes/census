extension Census.Thinning {
    public enum Limit {}
}

extension Census.Thinning.Limit {
    public static let leaf: Int = 200
    public static let share: Int = 35
    public static let heavy: Int = 300
    public static let depth: Int = 1
}
