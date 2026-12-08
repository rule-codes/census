extension Census {
    /// The hop count of a package, as `rule codes hops --json` prints it: how many of its Swift functions in a release
    /// build on macOS can change executor, start a task, reach code it cannot see, or do neither.
    public enum Hop {}
}
