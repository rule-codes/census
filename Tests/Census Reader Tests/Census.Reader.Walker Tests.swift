#if Reader && Store && Rules
    import Cardinal
    import Census
    import Package
    import Package_Graph_Syntax
    import Package_Manager_Model
    import Path
    import Tagged
    import Testing
    import Text
    import Version

    @testable import Census_Reader

    @Suite
    struct `Census.Reader.Walker Tests` {
        static func facts(_ source: Swift.String) -> Census.Reader.Facts {
            Census.Reader.Walker.facts(
                source: source,
                at: .init(package: "invented/swift-alpha", target: "Alpha", file: "Sources/Alpha/Alpha.swift")
            )
        }

        func paths(_ source: Swift.String) -> [Swift.String] {
            Self.facts(source).declarations.map(\.path.description)
        }

        func references(_ source: Swift.String) -> [Swift.String] {
            Self.facts(source).references.map {
                "\($0.from) \($0.written) \($0.position.rawValue)\($0.isGeneric ? " generic" : "")"
            }
        }

        @Test
        func `a file wholly inside an if is gated by the first condition's names, not the negated ones, and reads every condition`() {
            let gated = Self.facts(
                """
                import Alpha
                #if Either && !Embedded
                    struct Reply {}
                #else
                    #if HTTP
                        struct Other {}
                    #endif
                #endif
                """
            )
            #expect(gated.gate == .gated(["Either"]))
            #expect(gated.conditions == ["Either", "Embedded", "HTTP"])
            #expect(Self.facts("import Alpha\n").gate == .none)
            #expect(Self.facts("struct Open {}\n#if Either\nstruct Reply {}\n#endif\n").gate == .open)
        }

        @Test
        func `a body holds logic unless it is empty, sugar or only assignments, and its references name its member`() {
            let facts = Self.facts(
                """
                struct Sample {
                    let value: Int
                    let run = { (count: Int) in count * 2 }
                    let constant = 1
                    init(value: Int) { self.value = value }
                    init() {}
                    var doubled: Int { value * 2 }
                    var label: Label { .init(self) }
                    func forwarded() -> Int { Self.doubled(self) }
                    static func reaches(_ host: Host) -> Bool {
                        func local() -> Kernel.Clock { Kernel.Clock() }
                        return host.isGlobal && local() != nil
                    }
                }
                """
            )
            #expect(
                facts.members.map { "\($0.name) \($0.hasLogic)" } == [
                    "value false", "run true", "constant false", "init(value:) false", "init() false", "doubled true",
                    "label false", "forwarded() false", "reaches(_:) true",
                ]
            )
            #expect(
                facts.references.filter { $0.written.description == "Kernel.Clock" }.map { "\($0.member) \($0.position.rawValue)" }
                    == ["reaches(_:) body", "reaches(_:) body"]
            )
            #expect(facts.references.filter { $0.written.description == "Host" }.map(\.member) == ["reaches(_:)"])
            #expect(facts.references.filter { $0.written.description == "Self" }.map(\.member) == ["forwarded()"])
        }

        @Test
        func `a stored property of a lock type is a lock, with the reason written at it`() {
            let facts = Self.facts(
                """
                import Synchronization
                let shared = NSLock()
                final class Holder {
                    // REASON: a synchronous callback reads the state.
                    private let state: Mutex<[Int]>
                    static let table = Lock<Int>(0)
                    var gate: Synchronization.Mutex<Int>?, count: Int
                    let turn = Async.Semaphore(capacity: 1)
                    let many = Async.Semaphore(capacity: 4)
                    let raw: UnsafeMutablePointer<os_unfair_lock_s>
                    let wait = Thread.Executor.Wait.Condvar()
                    let blocking: Synchronizer.Blocking.Gate
                    var computed: Mutex<Int> { state }
                    func run() { let local = Mutex(0) }
                }
                protocol Locked { var lock: Mutex<Int> { get } }
                """
            )
            #expect(
                facts.locks.map { "\($0.owner) \($0.name) \($0.type) \($0.line.underlying)" } == [
                    " shared NSLock 2", "Holder state Mutex 5", "Holder table Lock 6", "Holder gate Mutex 7",
                    "Holder turn Async.Semaphore 8", "Holder raw os_unfair_lock_s 10",
                    "Holder wait Thread.Executor.Wait.Condvar 11", "Holder blocking Synchronizer.Blocking.Gate 12",
                ]
            )
            #expect(facts.locks.map(\.reason).filter { !$0.isEmpty } == ["a synchronous callback reads the state."])
            #expect(Census.Lock.type(written: ["Thread", "Mutex"]) == "Kernel.Thread.Mutex")
            #expect(Census.Lock.type(written: ["Semaphore"], permits: "2") == nil)
            #expect(Census.Lock.type(written: ["Spin"]) == nil)
        }

        @Test
        func `a type records whether it is frozen, whether it stays unfrozen, and its layout`() {
            let facts = Self.facts(
                """
                @frozen public struct Point<Scalar> {
                    public var x: Scalar
                    public let y: Swift.Int
                    public var sum: Int { 0 }
                    public static let zero = 0
                }
                // UNFROZEN: a registry that gains codes.
                public enum Code { case a, b(Int), c(value: String) }
                @_fixed_layout public enum Empty {}
                """
            )
            #expect(facts.declarations.map(\.isFrozen) == [true, false, true])
            #expect(facts.declarations.map(\.staysUnfrozen) == [false, true, false])
            #expect(facts.declarations.map(\.hasLayout) == [true, true, false])
            #expect(
                facts.declarations.map { $0.layout(of: facts.members) } == [
                    "x: $0, y: Int", "a, b(Int), c(value: String)", "",
                ]
            )
        }

        @Test
        func `nested types and types in extensions get their dotted path`() {
            let source = """
                enum Picture {
                    struct Encoded {
                        struct Pixel {}
                    }
                }
                extension Swift.String {
                    struct Counted {}
                }
                extension Picture.Encoded {
                    enum Channel { case red, green }
                }
                func make() {
                    struct Local {}
                }
                """
            #expect(
                paths(source) == [
                    "Picture", "Picture.Encoded", "Picture.Encoded.Pixel", "Swift.String.Counted",
                    "Picture.Encoded.Channel",
                ]
            )
            let facts = Self.facts(source)
            #expect(facts.declarations.map(\.isInExtension) == [false, false, false, true, true])
            #expect(facts.declarations.last?.cases == 2)
            #expect(facts.extensions.map(\.extended.description) == ["Swift.String", "Picture.Encoded"])
        }

        @Test
        func `a module selector keeps the type part and records the module`() {
            let source = """
                #if Byte
                extension Swift::String {
                    public struct Coder: Byte.Coding<Swift::String> {}
                }
                #endif
                """
            let facts = Self.facts(source)
            #expect(facts.declarations.count == 1)
            #expect(facts.declarations.first?.path == ["String", "Coder"])
            #expect(facts.declarations.first?.module == "Swift")
            #expect(facts.declarations.first?.condition == "Byte")
            #expect(facts.extensions.first?.module == "Swift")
            #expect(references(source).contains("String.Coder Swift::String generic_argument"))
        }

        @Test
        func `access, generic parameters, stored properties and inheritance`() {
            let source = """
                public extension Buffer {
                    struct Linear<Element: ~Copyable, Storage>: Sendable, Equatable {
                        var count: Int
                        let a, b: Element
                        var computed: Int { count }
                        var observed: Int = 0 { didSet {} }
                        static var shared: Int = 0
                    }
                    private struct Hidden {}
                }
                typealias Bytes = [UInt8]
                """
            let types = Self.facts(source).declarations
            #expect(types.map(\.access) == [.public, .private, .internal])
            #expect(types[0].generics == ["Element", "Storage"])
            #expect(types[0].stored == 4)
            #expect(types[0].inherits == ["Sendable", "Equatable"])
            #expect(types[0].cases == nil)
            #expect(types[2].kind == .typealias)
            #expect(types[2].aliased == "[UInt8]")
        }

        @Test
        func `reference positions`() {
            let source = """
                struct Holder<T>: Codable where T: Hashable {
                    var stored: Picture.Encoded.Pixel
                    var computed: Size { Size() }
                    func f(_ x: Point) -> Array<Pixel> {
                        let y = Picture.Color.red
                        return []
                    }
                    enum Shape { case circle(Radius) }
                    typealias Alias = Target.Kind
                    var generic: T
                }
                extension Picture.Encoded: Sendable {}
                """
            let found = references(source)
            #expect(found.contains("Holder Codable inheritance"))
            #expect(found.contains("Holder Hashable constraint"))
            #expect(found.contains("Holder T constraint generic"))
            #expect(found.contains("Holder Picture.Encoded.Pixel stored"))
            #expect(found.contains("Holder Size return"))
            #expect(found.contains("Holder Size body"))
            #expect(found.contains("Holder Point parameter"))
            #expect(found.contains("Holder Array return"))
            #expect(found.contains("Holder Pixel generic_argument"))
            #expect(found.contains("Holder Picture.Color body"))
            #expect(found.contains("Holder.Shape Radius case"))
            #expect(found.contains("Holder Target.Kind alias"))
            #expect(found.contains("Holder T stored generic"))
            #expect(found.contains(" Picture.Encoded extension"))
            #expect(found.contains("Picture.Encoded Sendable inheritance"))
            #expect(!found.contains("Holder Picture body"))
        }

        @Test
        func `imports with access, exported and condition`() {
            let source = """
                @_exported public import Byte
                internal import struct Swift.String
                #if canImport(Darwin)
                import Darwin
                #elseif os(Linux)
                import Glibc
                #endif
                """
            let imports = Self.facts(source).imports
            #expect(imports.map(\.module) == ["Byte", "Swift", "Darwin", "Glibc"])
            #expect(imports.map(\.access) == [.public, .internal, nil, nil])
            #expect(imports.map(\.isExported) == [true, false, false, false])
            #expect(imports[2].condition == "canImport(Darwin)")
            #expect(imports[3].condition == "!(canImport(Darwin)) && os(Linux)")
        }

        func members(_ source: Swift.String) -> [Swift.String] {
            Self.facts(source).members.map {
                "\($0.owner) \($0.kind) \($0.name) \($0.access)"
            }
        }

        @Test
        func `every member kind gets its reference name and its owner`() {
            let source = """
                struct Parser {
                    var count: Int
                    let a, b: Element
                    var computed: Swift.Int { count }
                    init(_ input: Input) {}
                    init?(named name: String, strict: Bool = false) {}
                    deinit {}
                    func parse(_ input: inout Input, from start: @escaping () -> Int, rest: Int...) -> Output? { nil }
                    func `repeat`() {}
                    subscript(index: Int) -> Element { a }
                    subscript(checked index: Int, _ other: Int) -> Element? { nil }
                    static func == (lhs: Self, rhs: Self) -> Bool { true }
                    enum Mode { case fast, slow(Int, limit: Double) }
                }
                protocol Shape {
                    associatedtype Unit
                    var area: Unit { get }
                    func scaled(by factor: Double) -> Self
                }
                func free(_ x: Int) {}
                let shared = 1
                """
            let facts = Self.facts(source)
            #expect(
                members(source) == [
                    "Parser var count internal", "Parser let a internal", "Parser let b internal",
                    "Parser var computed internal", "Parser init init(_:) internal",
                    "Parser init init(named:strict:) internal", "Parser func parse(_:from:rest:) internal",
                    "Parser func repeat() internal", "Parser subscript subscript(_:) internal",
                    "Parser subscript subscript(checked:_:) internal", "Parser func ==(_:_:) internal",
                    "Parser.Mode case fast internal", "Parser.Mode case slow internal",
                    "Shape var area internal", "Shape func scaled(by:) internal",
                    " func free(_:) internal", " let shared internal",
                ]
            )
            #expect(facts.members.map(\.isStored).prefix(4) == [true, true, true, false])
            #expect(facts.members.map(\.result).prefix(4) == ["Int", "Element", "Element", "Swift.Int"])
            #expect(facts.members[5].parameters == ["String", "Bool"])
            #expect(facts.members[6].parameters == ["inout Input", "@escaping () -> Int", "Int..."])
            #expect(facts.members[6].result == "Output?")
            #expect(facts.members[9].result == "Element?")
            #expect(facts.members[10].isStatic)
            #expect(facts.members[12].parameters == ["Int", "Double"])
            #expect(facts.members[13].isStored == false)
            #expect(facts.members.last?.isStored == true)
        }

        @Test
        func `a member takes the access of its extension, protocol or enum unless it writes its own`() {
            let source = """
                public extension Buffer {
                    func read() {}
                    internal func hidden() {}
                    struct Linear { var count: Int }
                }
                private extension Buffer {
                    func secret() {}
                }
                public protocol Source {
                    func next() -> Int
                }
                extension Source {
                    func twice() {}
                }
                public enum Mode {
                    case fast
                    var slow: Bool { false }
                    public private(set) static var current = 0
                }
                """
            let facts = Self.facts(source)
            #expect(
                members(source) == [
                    "Buffer func read() public", "Buffer func hidden() internal", "Buffer.Linear var count internal",
                    "Buffer func secret() fileprivate", "Source func next() public", "Source func twice() internal",
                    "Mode case fast public", "Mode var slow internal", "Mode var current public",
                ]
            )
            #expect(facts.members.map(\.isInExtension) == [true, true, false, true, false, true, false, false, false])
        }

        @Test
        func `static, mutating, async, throws, generics and condition`() {
            let source = """
                extension Stack {
                    #if os(Linux)
                    mutating func push<T, U: Sendable>(_ value: T, with other: U) async throws(Stack.Error) {}
                    #else
                    class func make() throws -> Self { fatalError() }
                    #endif
                    static var shared: Self { get async throws { fatalError() } }
                    var first: Int { mutating get { 0 } }
                    func each(_ body: (Int) throws -> Void) rethrows {}
                    subscript<K>(key: K) -> Int { get throws(Missing) { 0 } }
                    func pair() -> (
                        left: Int,
                        right: Int
                    ) { (0, 0) }
                }
                """
            let found = Self.facts(source).members
            #expect(found.map(\.name) == ["push(_:with:)", "make()", "shared", "first", "each(_:)", "subscript(_:)", "pair()"])
            #expect(found.map(\.isStatic) == [false, true, true, false, false, false, false])
            #expect(found.map(\.isMutating) == [true, false, false, true, false, false, false])
            #expect(found.map(\.isAsync) == [true, false, true, false, false, false, false])
            #expect(found.map(\.thrown) == ["Stack.Error", "throws", "throws", "", "rethrows", "Missing", ""])
            #expect(found.map(\.generics) == [["T", "U"], [], [], [], [], ["K"], []])
            #expect(found.map(\.condition) == ["os(Linux)", "!(os(Linux))", "", "", "", "", ""])
            #expect(found[4].parameters == ["(Int) throws -> Void"])
            #expect(found[6].result == "( left: Int, right: Int )")
            #expect(found.allSatisfy { !$0.isStored })
            #expect(found.map(\.line) == [3, 5, 7, 8, 9, 10, 11])
        }

        @Test
        func `members local to a body are left out`() {
            let source = """
                struct Outer {
                    func run() {
                        let local = 1
                        func helper() {}
                        struct Inner { var x: Int; func f() {} }
                        _ = { let captured = 2 }
                    }
                    var computed: Int {
                        let inside = 1
                        return inside
                    }
                    var observed: Int = 0 {
                        didSet { let old = oldValue }
                    }
                }
                """
            #expect(
                members(source) == ["Outer func run() internal", "Outer var computed internal", "Outer var observed internal"]
            )
            #expect(Self.facts(source).members.map(\.isStored) == [false, false, true])
        }

        @Test
        func `member uses are counted by the name the use site writes`() {
            let source = """
                func run() {
                    let x = buffer.count
                    buffer.append(1)
                    buffer.insert(2, at: 0)
                    buffer.insert(3, at: 1)
                    parse(input, from: start)
                    let mode: Mode = .fast
                    let other = Mode.slow(1, limit: 2)
                    show(.named("a"))
                    values.map { $0.count }
                    values.reduce(0) { $0 + $1 }
                    let f = buffer.remove(at:)
                    Swift.print(x)
                    `repeat`.`default`()
                    cast<Int>(x)
                    _ = Picture.Encoded.Pixel(1)
                    _ = self.storage?.first!.id
                }
                """
            let uses = Dictionary(uniqueKeysWithValues: Self.facts(source).uses.map { ($0.name, $0.count) })
            #expect(
                uses == [
                    "count": 2, "append(_:)": 1, "insert(_:at:)": 2, "parse(_:from:)": 1, "fast": 1,
                    "slow(_:limit:)": 1, "show(_:)": 1, "named(_:)": 1, "map()": 1, "reduce(_:)": 1,
                    "remove(at:)": 1, "print(_:)": 1, "default()": 1, "cast(_:)": 1, "storage": 1, "first": 1, "id": 1,
                ]
            )
        }

        @Test
        func `a macro is declared at a path, as a type is`() {
            let source = """
                public enum Alpha {}
                @freestanding(expression) public macro beta<T>(_ value: T) -> T = #externalMacro(module: "AlphaMacros", type: "Beta")
                @attached(member) macro Gamma() = #externalMacro(module: "AlphaMacros", type: "Gamma")
                """
            let facts = Self.facts(source)
            #expect(facts.declarations.map(\.path.description) == ["Alpha", "beta", "Gamma"])
            #expect(facts.declarations.map(\.kind) == [.enum, .macro, .macro])
            #expect(facts.declarations.map(\.access) == [.public, .public, .internal])
            #expect(facts.declarations[1].generics == ["T"])
        }

        @Test
        func `a type in a constrained extension carries the extension's requirements`() {
            let source = """
                public struct Tagged<Tag, Value> {}
                extension Tagged where Tag == Alpha,   Value: Sendable {
                    public enum Failure {}
                    public typealias Raw = Value
                }
                extension Tagged {
                    public struct Plain {}
                }
                """
            let facts = Self.facts(source)
            #expect(facts.declarations.map(\.path.description) == ["Tagged", "Tagged.Failure", "Tagged.Raw", "Tagged.Plain"])
            #expect(facts.declarations.map(\.requirements) == ["", "Tag == Alpha, Value: Sendable", "Tag == Alpha, Value: Sendable", ""])
        }

        @Test
        func `a member records the name of each parameter inside its body, and each default as written`() {
            let source = """
                public struct Alpha {
                    public func move(to target: Int, by step: Int = 1, _ rest: String = "ab") {}
                    public init(value: Int) {}
                    public subscript(index position: Int) -> Int { position }
                }
                public enum Beta {
                    case gamma(Int, label: String = "none")
                }
                """
            let members = Self.facts(source).members.map { "\($0.name) \($0.names) \($0.defaults)" }
            #expect(
                members == [
                    #"move(to:by:_:) ["target", "step", "rest"] ["", "1", "\"ab\""]"#,
                    #"init(value:) ["value"] [""]"#,
                    #"subscript(index:) ["position"] [""]"#,
                    #"gamma ["_", "label"] ["", "\"none\""]"#,
                ]
            )
        }

        @Test
        func `a reference in a member's head or body carries that member's name`() {
            let source = """
                public struct Alpha {
                    public func move(to target: Beta) -> Gamma { fatalError() }
                    public var delta: Delta
                    func body() { let epsilon: Epsilon = .init() }
                }
                """
            let references = Self.facts(source).references
                .filter { ["Beta", "Gamma", "Delta", "Epsilon"].contains($0.written.description) }
                .map { "\($0.written) \($0.position.rawValue) \($0.member)" }
            #expect(references == ["Beta parameter move(to:)", "Gamma return move(to:)", "Delta stored delta", "Epsilon body body()"])
        }
    }
#endif
