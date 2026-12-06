#if Reader
    internal import Cardinal
    public import Census
    internal import SwiftParser
    internal import SwiftSyntax

    extension Census.Reader {
        /// Reads one Swift source file into `Facts`, by syntax alone.
        ///
        /// Types are named by their dotted path, resolved through syntactic
        /// nesting and through the extended type of an enclosing extension.
        /// Types declared inside a function, accessor or closure body are local
        /// and left out. Every `#if` clause is read.
        public enum Walker {}
    }

    extension Census.Reader.Walker {
        static func facts(source: Swift.String, at location: Location) -> Census.Reader.Facts {
            let tree = Parser.parse(source: source)
            let visitor = Visitor(tree: tree, at: location)
            visitor.walk(tree)
            var facts = visitor.facts
            facts.lines = Self.lines(source)
            facts.gate = .init(statements: tree.statements)
            let conditions = Census.Reader.Conditions()
            conditions.walk(tree)
            facts.conditions = conditions.identifiers
            facts.uses = visitor.uses.sorted { $0.key < $1.key }.map { name, count in
                .init(package: location.package, target: location.target, name: name, count: Cardinal(Swift.UInt(count)))
            }
            return facts
        }

        static func lines(_ source: Swift.String) -> Swift.Int {
            var count = 0
            var last: Swift.UInt8 = 0x0A
            for byte in source.utf8 {
                if byte == 0x0A { count += 1 }
                last = byte
            }
            return last == 0x0A ? count : count + 1
        }
    }
#endif
