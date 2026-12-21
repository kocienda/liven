import CoreGraphics
import Foundation
import LivenEngine
import os
import simd
import Synchronization

/// Bingo, the arithmetic a value may be written in: a string that starts with `=` is an expression, worked out when
/// the file is read. It has numbers, points (`[x, y]`) and words (`'accent'`), `+ - * /`, unary minus, parentheses,
/// comparisons, `if … then … else …`, calls and names, and nothing else: no statements, no assignment and no loops.
/// A file names its own values and functions in one `bingo` block of `let` and `fn` lines (`Program`); the names a
/// value may read beside those, `i` and `n` under an `each`, the scene's beats and the frame's size, are its `Scope`.
public enum Bingo {
    /// What an expression gives: a number, a point, or a word. A word is a quoted literal in a value's place, or what
    /// `join` gives; it is compared by `==` and `!=`, chosen by `if`, and takes no arithmetic.
    public enum Value: Equatable, CustomStringConvertible {
        case number(Double)
        case point(Double, Double)
        /// A point in three dimensions, `[x, y, z]`: x right, y up and z toward the viewer, right-handed, a value of formulas alone.
        case point3(Double, Double, Double)
        case word(String)
        /// A list of any values, `[a, b, c]`, taken apart by place, `v[0]`: what a `fn` gives that gives several.
        case list(List)
        /// A turn in depth, made by `turning` or read off a joint: composed by `*`, refused every other arithmetic.
        indirect case turn(Turn3)
        /// A transform in depth, a move after a turn and perhaps a scale, made by `transform` or read off a joint:
        /// composed by `*` and taken by no key.
        indirect case transform(Transform3)

        /// The value as a table holds a value read from a file: a `Double`, `[Double, Double]`, `[Double, Double, Double]`
        /// or a `String`. A turn is its three degrees, as `turn` writes one; a transform has none, every key refusing it.
        public var tomlValue: Any {
            switch self {
            case .number(let d): return d
            case .point(let x, let y): return [x, y]
            case .point3(let x, let y, let z): return [x, y, z]
            case .word(let s): return s
            case .list(let parts): return parts.map(\.tomlValue)
            case .turn(let q): return Scene.degrees(of: q)
            case .transform: return description
            }
        }

        /// `a number`, `a point` or `a word`, for a refusal that names what it was given.
        public var kind: String {
            switch self {
            case .number: return "a number"
            case .point: return "a point"
            case .point3: return "a point in three dimensions"
            case .word: return "a word"
            case .list: return "a list"
            case .turn: return "a turn"
            case .transform: return "a transform"
            }
        }

        /// The value as `join` writes it into a word: a number, a point or a list as Bingo writes it, a word as it is.
        public var text: String {
            switch self {
            case .word(let s): return s
            default: return description
            }
        }

        public var description: String {
            switch self {
            case .number(let d): return CastMembers.written(d)
            case .point(let x, let y): return "[\(CastMembers.written(x)), \(CastMembers.written(y))]"
            case .point3(let x, let y, let z): return "[\(CastMembers.written(x)), \(CastMembers.written(y)), \(CastMembers.written(z))]"
            case .word(let s): return "'\(s)'"
            case .list(let parts): return "[" + parts.map(\.description).joined(separator: ", ") + "]"
            case .turn(let q): return Bingo.written(turn: q)
            case .transform(let m): return Bingo.written(transform: m)
            }
        }
    }

    /// Where an expression breaks: the offset, in characters from the start of the written string (its `=`
    /// included), and what was expected there, as `PathData.ParseError` says it.
    public struct Failure: Error, Equatable, CustomStringConvertible {
        public let offset: Int
        public let expected: String
        public var description: String { "\(expected) at offset \(offset)" }

        public init(offset: Int, expected: String) {
            self.offset = offset
            self.expected = expected
        }
    }

    /// A parsed expression: each node keeps the offset it was read at, so a refusal while working it out says where.
    final class Expression {
        indirect enum Kind {
            case number(Double)
            /// A name read free, interned when the formula is parsed.
            case name(Symbol)
            /// A `fn`'s parameter or a `sum`'s index, resolved when the formula is parsed: its slot among the locals
            /// of the `fn` or formula it is written in, and its name as written.
            case local(Int, Symbol)
            /// One of the names Bingo gives itself, `t`, `pose`, `pi`, `i`, `n`, `frame_w`, `frame_h` and the light's four, read where
            /// Table T01 reads it.
            case reserved(Reserved)
            /// A quoted literal, `'window-2'`: a thing's, a field's or a curve's name where a function reads a name,
            /// and a word everywhere else.
            case quoted(String)
            case call(Callee, [Expression])
            case point(Expression, Expression)
            /// `[a, b, c, …]` of one part or three and more: three numbers are a point in three dimensions.
            case list([Expression])
            /// `v[k]`: part `k` of a list, a point or a point in three dimensions.
            case index(Expression, Expression)
            case negate(Expression)
            /// A run of operators of one precedence, `a + b - c` or `a * b / c`: the first operand and each operator
            /// after it with its operand, worked out left to right. Read and worked by a loop, so a run of any length
            /// costs no stack; the operators are read once, when the formula is parsed.
            case chain(Expression, Links)
            case compare(Comparison, Expression, Expression)
            case choose(Expression, Expression, Expression)
            /// `sum(k, count, formula)`: `formula` worked out with the index `k` from 0 to `count - 1`, and added. The
            /// index takes the slot after the locals around it.
            case total(String, Int, Expression, Expression)
            /// `list(k, count, formula)`: `formula` worked out with the index `k` from 0 to `count - 1`, as `sum`
            /// binds it, and the values kept in order, as `[f(0), f(1), …]` written out would give them.
            case gather(String, Int, Expression, Expression)
            /// `ago(seconds, formula)` (`back`) or `at_time(time, formula)`: `formula` worked out as of another moment,
            /// the time worked out in the frame as it is.
            case moment(back: Bool, Expression, Expression)
        }

        /// One operator of a `chain` and the operand after it, with the operator's offset, where a refusal of that
        /// step is said.
        struct Link {
            let op: Arith
            let operand: Expression
            let offset: Int
        }

        /// A `chain`'s links: the first held in place and the rest in an array, which a run of one operator, the
        /// commonest, leaves empty and so never allocates. Read as a collection of links either way.
        struct Links: RandomAccessCollection {
            let head: Link
            let rest: [Link]

            init(head: Link, rest: [Link] = []) {
                self.head = head
                self.rest = rest
            }

            /// Each link with its operand given by `operand`, made with no array between where there is one link.
            func map(operands operand: (Expression) throws -> Expression) rethrows -> Links {
                func moved(_ l: Link) throws -> Link { Link(op: l.op, operand: try operand(l.operand), offset: l.offset) }
                return Links(head: try moved(head), rest: rest.isEmpty ? [] : try rest.map(moved))
            }

            var startIndex: Int { 0 }
            var endIndex: Int { rest.count + 1 }
            subscript(i: Int) -> Link { i == 0 ? head : rest[i - 1] }
        }

        /// Written once, when it is made. A `let`, which the evaluator reads with no retain: a `var` here cost every
        /// walk of the tree five to ten percent.
        let kind: Kind
        let offset: Int

        init(_ kind: Kind, at offset: Int) {
            self.kind = kind
            self.offset = offset
        }

        /// A tree released where this thread's stack is low is taken apart here a level at a time, rather than by the
        /// release's own recursion, which would run out: its children are held past its own release and let go on
        /// `releases`, whose thread starts each turn with its whole stack, so the release goes on there until that
        /// stack runs low and hands what is left on again. A node another tree shares is left to that tree. The
        /// node's `kind` is never written, so it stays a `let`, which every walk reads with no retain.
        deinit {
            guard Cores.stackLow() else { return }
            Expression.park(children)
        }

        /// `nodes` held and let go on `releases`: out of line, so a release whose stack is not low pays nothing for it.
        @inline(never) static func park(_ nodes: [Expression]) {
            guard !nodes.isEmpty else { return }
            let held = Held(nodes)
            releases.async { withExtendedLifetime(held) {} }
        }

        /// The queue a tree released where the stack ran low is let go on, a level of stack at a time.
        static let releases = DispatchQueue(label: "liven.bingo.releases")

        /// Nodes handed to `releases`: immutable once made, so another thread may let them go.
        final class Held: @unchecked Sendable {
            let nodes: [Expression]
            init(_ nodes: [Expression]) { self.nodes = nodes }
        }

        /// The expressions directly inside it.
        var children: [Expression] {
            switch kind {
            case .number, .quoted, .name, .local, .reserved: return []
            case .call(_, let args): return args
            case .list(let parts): return parts
            case .point(let a, let b), .index(let a, let b), .compare(_, let a, let b), .total(_, _, let a, let b), .gather(_, _, let a, let b), .moment(_, let a, let b):
                return [a, b]
            case .negate(let a): return [a]
            case .chain(let first, let links): return [first] + links.map(\.operand)
            case .choose(let c, let a, let b): return [c, a, b]
            }
        }

        /// Whether `test` holds of it or of any expression inside it.
        /// A tree nested past what this thread's stack holds answers true, the answer that keeps nothing.
        /// `floor` is the thread's, read once for the whole walk rather than at every node.
        func contains(where test: (Expression) -> Bool, floor: UInt = Cores.stackFloor()) -> Bool {
            if test(self) || Cores.stackBelow(floor) { return true }
            switch kind {
            case .number, .quoted, .name, .local, .reserved: return false
            case .call(_, let args): return args.contains { $0.contains(where: test, floor: floor) }
            case .point(let a, let b), .index(let a, let b), .compare(_, let a, let b), .total(_, _, let a, let b), .gather(_, _, let a, let b), .moment(_, let a, let b):
                return a.contains(where: test, floor: floor) || b.contains(where: test, floor: floor)
            case .chain(let first, let links): return first.contains(where: test, floor: floor) || links.contains { $0.operand.contains(where: test, floor: floor) }
            case .list(let parts): return parts.contains { $0.contains(where: test, floor: floor) }
            case .negate(let a): return a.contains(where: test, floor: floor)
            case .choose(let c, let a, let b): return c.contains(where: test, floor: floor) || a.contains(where: test, floor: floor) || b.contains(where: test, floor: floor)
            }
        }

        /// Every name it reads as a value, and every function it calls, for the block's check that nothing reads itself.
        /// A tree nested past what this thread's stack holds is read no deeper: working it out refuses it in words.
        func references(names: inout Set<String>, calls: inout Set<String>) {
            if Cores.stackLow() { return }
            switch kind {
            case .number, .quoted: break
            case .name(let s): names.insert(s.text)
            // A local is reported by its name as written, as before it was resolved.
            case .local(_, let s): names.insert(s.text)
            case .reserved(let r): names.insert(r.text)
            case .call(let f, let args):
                calls.insert(f.name)
                for a in args { a.references(names: &names, calls: &calls) }
            case .point(let a, let b), .index(let a, let b), .compare(_, let a, let b):
                a.references(names: &names, calls: &calls)
                b.references(names: &names, calls: &calls)
            case .chain(let first, let links):
                first.references(names: &names, calls: &calls)
                for l in links { l.operand.references(names: &names, calls: &calls) }
            case .list(let parts): for a in parts { a.references(names: &names, calls: &calls) }
            case .negate(let a): a.references(names: &names, calls: &calls)
            case .choose(let c, let a, let b):
                c.references(names: &names, calls: &calls)
                a.references(names: &names, calls: &calls)
                b.references(names: &names, calls: &calls)
            case .total(let k, _, let count, let body), .gather(let k, _, let count, let body):
                count.references(names: &names, calls: &calls)
                // The index is bound inside the formula, so its name there reads no `let`.
                var inner = Set<String>()
                body.references(names: &inner, calls: &calls)
                names.formUnion(inner.subtracting([k]))
            case .moment(let back, let when, let body):
                calls.insert(back ? "ago" : "at_time")
                when.references(names: &names, calls: &calls)
                body.references(names: &names, calls: &calls)
            }
        }

        /// It with each name that is a `fn`'s parameter or a `sum`'s index resolved to its slot, and each other name
        /// Bingo gives itself made its node: `locals` are the names bound around it, slot by slot, the innermost
        /// last, so a name bound twice is the inner one's. A local comes first, as rule 1 of Table T01 does.
        /// A tree nested past what this thread's stack holds is refused in words, as the parser refuses one. `floor`
        /// is the thread's, read once for the whole walk rather than at every node.
        func resolved(_ locals: [String], floor: UInt = Cores.stackFloor()) throws -> Expression {
            if Cores.stackBelow(floor) { throw Failure(offset: offset, expected: "a formula nested less deep: it is nested too deep to read here") }
            switch kind {
            case .number, .quoted, .local, .reserved: return self
            case .name(let s):
                if let k = locals.lastIndex(of: s.text) { return Expression(.local(k, s), at: offset) }
                if let r = Reserved(s) { return Expression(.reserved(r), at: offset) }
                return self
            case .call(let f, let args): return try Expression(.call(f, args.map { try $0.resolved(locals, floor: floor) }), at: offset)
            case .point(let a, let b): return try Expression(.point(a.resolved(locals, floor: floor), b.resolved(locals, floor: floor)), at: offset)
            case .list(let parts): return try Expression(.list(parts.map { try $0.resolved(locals, floor: floor) }), at: offset)
            case .index(let v, let k): return try Expression(.index(v.resolved(locals, floor: floor), k.resolved(locals, floor: floor)), at: offset)
            case .negate(let a): return try Expression(.negate(a.resolved(locals, floor: floor)), at: offset)
            case .chain(let first, let links):
                return try Expression(.chain(first.resolved(locals, floor: floor), links.map(operands: { try $0.resolved(locals, floor: floor) })), at: offset)
            case .compare(let op, let a, let b): return try Expression(.compare(op, a.resolved(locals, floor: floor), b.resolved(locals, floor: floor)), at: offset)
            case .choose(let c, let a, let b): return try Expression(.choose(c.resolved(locals, floor: floor), a.resolved(locals, floor: floor), b.resolved(locals, floor: floor)), at: offset)
            case .total(let k, _, let count, let body):
                return try Expression(.total(k, locals.count, count.resolved(locals, floor: floor), body.resolved(locals + [k], floor: floor)), at: offset)
            case .gather(let k, _, let count, let body):
                return try Expression(.gather(k, locals.count, count.resolved(locals, floor: floor), body.resolved(locals + [k], floor: floor)), at: offset)
            case .moment(let back, let when, let body): return try Expression(.moment(back: back, when.resolved(locals, floor: floor), body.resolved(locals, floor: floor)), at: offset)
            }
        }
    }

    // MARK: - Reading

    /// A name interned: its number in a table the whole process shares, and its text. Two symbols of one text are
    /// one symbol, compared and hashed by their number alone, so a table keyed by them reads no text.
    public struct Symbol: Hashable, Comparable, ExpressibleByStringLiteral, CustomStringConvertible, Sendable {
        let id: Int
        public let text: String
        /// Whether it is a hole, `$name`, a param its use moves in time: read off its text once, when it is interned.
        let hole: Bool

        /// `text`'s symbol, the same for every call with that text.
        public init(_ text: String) {
            self = Symbol.table.intern(text)
        }

        public init(stringLiteral text: String) {
            self.init(text)
        }

        fileprivate init(id: Int, text: String) {
            self.id = id
            self.text = text
            self.hole = text.hasPrefix("$")
        }

        public static func == (a: Symbol, b: Symbol) -> Bool { a.id == b.id }
        public func hash(into hasher: inout Hasher) { hasher.combine(id) }
        public static func < (a: Symbol, b: Symbol) -> Bool { a.text < b.text }
        public var description: String { text }

        /// Every text interned so far, in sixteen stripes each under a lock of its own, the stripe chosen by the
        /// text's hash before any lock is taken, so the expansion's workers, which intern every name of every program
        /// they read, wait on one another only where two ask one stripe at once. A symbol's number is its place in its
        /// stripe times sixteen plus the stripe's, so no two texts share one.
        private final class Table: @unchecked Sendable {
            /// A text with its hash, worked out once, so a stripe's table hashes an `Int` under its lock.
            struct Key: Hashable {
                let text: String
                let hash: Int
                static func == (a: Key, b: Key) -> Bool { a.hash == b.hash && a.text == b.text }
                func hash(into hasher: inout Hasher) { hasher.combine(hash) }
            }
            static let count = 16
            let stripes: [OSAllocatedUnfairLock<[Key: Symbol]>] = (0 ..< count).map { _ in OSAllocatedUnfairLock(initialState: [:]) }

            func intern(_ text: String) -> Symbol {
                let hash = text.hashValue
                let key = Key(text: text, hash: hash)
                let n = Int(UInt(bitPattern: hash) % UInt(Table.count))
                return stripes[n].withLockUnchecked { ids in
                    if let found = ids[key] { return found }
                    let made = Symbol(id: ids.count * Table.count + n, text: text)
                    ids[key] = made
                    return made
                }
            }
        }
        private static let table = Table()

        static let place: Symbol = "place"
        static let travel: Symbol = "travel"
        static let column: Symbol = "column"
    }

    /// The names Bingo gives itself, each read in Table T01's place for it: `t` and `pose` from the frame, `i` and
    /// `n` from the copy, `frame_w` and `frame_h` from the frame's size, `pi`, and `light_from`, `light_amount`,
    /// `light_sky` and `light_shine` from the scope's light (`Scope.light`, or on a panel the manner's fixed light).
    /// A `let` and a parameter may not take one, so only what a scope is given while a formula is worked out stands
    /// in for it: a step formula's own names, a list's name, and for `pi`, `frame_w`, `frame_h` and the light's a beat.
    enum Reserved: CaseIterable {
        case t, pose, pi, i, n, frameW, frameH, lightFrom, lightAmount, lightSky, lightShine

        var text: String {
            switch self {
            case .t: "t"
            case .pose: "pose"
            case .pi: "pi"
            case .i: "i"
            case .n: "n"
            case .frameW: "frame_w"
            case .frameH: "frame_h"
            case .lightFrom: "light_from"
            case .lightAmount: "light_amount"
            case .lightSky: "light_sky"
            case .lightShine: "light_shine"
            }
        }

        /// Its symbol, as a beat or a step's name of the same text is keyed by.
        var symbol: Symbol { Reserved.symbols[self]! }
        private static let symbols: [Reserved: Symbol] = Dictionary(uniqueKeysWithValues: allCases.map { ($0, Symbol($0.text)) })
        private static let byText: [String: Reserved] = Dictionary(uniqueKeysWithValues: allCases.map { ($0.text, $0) })

        init?(_ s: Symbol) {
            guard let r = Reserved.byText[s.text] else { return nil }
            self = r
        }
    }

    /// A call's function as it is parsed: its name, interned, and what Bingo itself has of that name, which cannot
    /// change. A file's own `fn` of the name is looked up first where it is called, by the symbol, except for a reader,
    /// which no `fn` replaces.
    struct Callee {
        enum Kind {
            case reader, list, outline, ease, format, shotLength, sum, pair, vel
            /// `material('name', 'key')` and `material('key')`: a number of a thing's material, read off the scene.
            case material
            /// `jaunt('name')` and `jaunt()`: how far past true a thing moves, read off the scene, or, in a move's
            /// arithmetic, the jaunt of the thing the move is used on (`Scope.jaunt`).
            case jaunt
            /// `hang('name')` and `hang()`: which way a thing hangs from its pivot at rest, read off the scene and fixed for
            /// the movie, as `jaunt` is.
            case hang
            /// `trip_time(dur, distance)`: the law of timing, from the jaunt and the material's weight of the thing it
            /// is on, read off the scene or, in a move's arithmetic, from its scope (`Scope.jaunt`, `Scope.weight`).
            case tripTime
            /// `route_at` and `route_heading`: a point and a heading of a route, read off the scene (`RouteShape.swift`).
            case route
            /// `joint`, `joint_seen`, `joint_turn` and `joint_frame`: a joint of a use in depth, read off the scene; and
            /// `world`, where any thing stands in the world.
            case joint
            case builtIn(Function)
            case unknown
        }

        let symbol: Symbol
        let kind: Kind
        /// The numeric body a built-in of this name is called on first, where it has one (`Compiled.Native`).
        let native: Compiled.Native?
        var name: String { symbol.text }

        init(_ name: String) {
            symbol = Symbol(name)
            var native: Compiled.Native? = nil
            if Bingo.readers.contains(name) { kind = .reader }
            else if Bingo.listFunctions.contains(name) { kind = .list }
            else if Bingo.outlineReaders.contains(name) { kind = .outline }
            else if name == "ease" { kind = .ease }
            else if name == "format" { kind = .format }
            else if name == "shot_length" { kind = .shotLength }
            else if name == "material" { kind = .material }
            else if name == "jaunt" { kind = .jaunt }
            else if name == "hang" { kind = .hang }
            else if name == "trip_time" { kind = .tripTime }
            else if name == "sum" { kind = .sum }
            else if Bingo.pairReaders.contains(name) { kind = .pair }
            else if Bingo.velReaders.contains(name) || Bingo.strikeReaders.contains(name) { kind = .vel }
            else if Bingo.routeReaders.contains(name) { kind = .route }
            else if Bingo.jointReaders.contains(name) { kind = .joint }
            else if let f = Bingo.functions[name] { kind = .builtIn(f); native = Compiled.Native.byName[name] }
            else { kind = .unknown }
            self.native = native
        }
    }

    static let keywords: Set<String> = ["if", "then", "else", "let", "fn"]

    struct Token {
        enum Kind: Equatable {
            case number(Double)
            case name(String)
            case quoted(String)
            case symbol(String)
        }

        let kind: Kind
        let offset: Int

        var symbol: String? {
            if case .symbol(let s) = kind { return s }
            return nil
        }

        var name: String? {
            if case .name(let s) = kind { return s }
            return nil
        }
    }

    /// `chars` from `start` read into tokens; spaces, tabs and line ends separate them. With `template`, a cast member's
    /// block is read as a template (`Bingo.Template`): `$name` is a name token `$name`, a hole a use's param fills, and
    /// is refused where it touches a name or a number before it, which the filled text would read as one token; any
    /// other `$`, and a `"…"` literal holding one, is refused.
    static func tokens(_ chars: [Character], from start: Int, template: Bool = false) throws -> [Token] {
        var out: [Token] = []
        var i = start
        func isDigit(_ c: Character) -> Bool { c.isASCII && c.isNumber }
        func isLetter(_ c: Character) -> Bool { c.isASCII && (c.isLetter || c == "_") }
        while i < chars.count {
            let c = chars[i]
            if c == " " || c == "\t" || c == "\n" || c == "\r" { i += 1; continue }
            let at = i
            if isDigit(c) || c == "." {
                // A number as a move's arithmetic always read it: digits and points, then an exponent (`1e-05`).
                while i < chars.count, isDigit(chars[i]) || chars[i] == "." { i += 1 }
                if i < chars.count, chars[i] == "e" || chars[i] == "E" {
                    var j = i + 1
                    if j < chars.count, chars[j] == "-" || chars[j] == "+" { j += 1 }
                    if j < chars.count, isDigit(chars[j]) {
                        i = j
                        while i < chars.count, isDigit(chars[i]) { i += 1 }
                    }
                }
                guard let v = Double(String(chars[at..<i])) else {
                    throw Failure(offset: at, expected: "a number, not `\(String(chars[at..<i]))`")
                }
                out.append(Token(kind: .number(v), offset: at))
                continue
            }
            if isLetter(c) {
                while i < chars.count, isLetter(chars[i]) || isDigit(chars[i]) { i += 1 }
                out.append(Token(kind: .name(String(chars[at..<i])), offset: at))
                continue
            }
            if c == "'" || c == "\"" {
                // A thing's name in quotes, to the same quote on the same line: ids carry hyphens, so a bare one
                // would read as subtraction.
                var j = i + 1
                while j < chars.count, chars[j] != c, chars[j] != "\n", chars[j] != "\r" { j += 1 }
                guard j < chars.count, chars[j] == c else { throw Failure(offset: at, expected: "a closing `\(c)`") }
                if template, c == "\"", chars[(i + 1)..<j].contains("$") {
                    throw Failure(offset: at, expected: "no `$` in a `\"…\"` literal of a template")
                }
                out.append(Token(kind: .quoted(String(chars[(i + 1)..<j])), offset: at))
                i = j + 1
                continue
            }
            if c == "$" {
                if template, i + 1 < chars.count, isLetter(chars[i + 1]),
                   at == start || !(isLetter(chars[at - 1]) || isDigit(chars[at - 1]) || chars[at - 1] == ".") {
                    i += 1
                    while i < chars.count, isLetter(chars[i]) || isDigit(chars[i]) { i += 1 }
                    out.append(Token(kind: .name(String(chars[at..<i])), offset: at))
                    continue
                }
                throw Failure(offset: at, expected: "a `$name` is a cast member's param; in a movie write the name bare")
            }
            let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil
            switch c {
            case "+", "-", "*", "/", "(", ")", "[", "]", ",":
                out.append(Token(kind: .symbol(String(c)), offset: at))
                i += 1
            case "<", ">", "=", "!":
                if next == "=" {
                    out.append(Token(kind: .symbol(String(c) + "="), offset: at))
                    i += 2
                } else if c == "!" {
                    throw Failure(offset: at, expected: "`!=`, not `!` alone")
                } else {
                    out.append(Token(kind: .symbol(String(c)), offset: at))
                    i += 1
                }
            default:
                throw Failure(offset: at, expected: "a number, a name or an operator, not `\(c)`")
            }
        }
        return out
    }

    /// Reads tokens into expressions, after Spec S01's grammar.
    struct Parser {
        let tokens: [Token]
        /// The offset just past the text, where a missing token is expected.
        let end: Int
        var p = 0
        /// Whether the file defines its own `fn sum`, which `sum(…)` then calls: the total is what `sum(…)` means
        /// only where the file has no `sum` of its own.
        var ownSum = false
        /// Where this thread's stack stops being read into: a formula nested past it is refused in words.
        let stackFloor = Cores.stackFloor()

        init(_ tokens: [Token], end: Int) {
            self.tokens = tokens
            self.end = end
        }

        var here: Int { p < tokens.count ? tokens[p].offset : end }
        var atEnd: Bool { p >= tokens.count }

        func peek(_ symbol: String) -> Bool { p < tokens.count && tokens[p].symbol == symbol }
        func peekName(_ word: String) -> Bool { p < tokens.count && tokens[p].name == word }

        mutating func expect(_ symbol: String) throws {
            guard peek(symbol) else { throw Failure(offset: here, expected: "`\(symbol)`") }
            p += 1
        }

        mutating func expectWord(_ word: String) throws {
            guard peekName(word) else { throw Failure(offset: here, expected: "`\(word)`") }
            p += 1
        }

        /// A refusal of a formula nested deeper than this thread's stack can read, before it runs out.
        func checkStack() throws {
            if Cores.stackBelow(stackFloor) { throw Failure(offset: here, expected: "a formula nested less deep: it is nested too deep to read here") }
        }

        mutating func expression() throws -> Expression {
            try checkStack()
            if peekName("if") {
                let at = here
                p += 1
                let c = try expression()
                try expectWord("then")
                let a = try expression()
                try expectWord("else")
                let b = try expression()
                return Expression(.choose(c, a, b), at: at)
            }
            return try compare()
        }

        mutating func compare() throws -> Expression {
            let l = try sum()
            for op in Comparison.allCases where peek(op.text) {
                let at = here
                p += 1
                let r = try sum()
                return Expression(.compare(op, l, r), at: at)
            }
            return l
        }

        mutating func sum() throws -> Expression {
            let first = try product()
            var head: Expression.Link?
            var rest: [Expression.Link] = []
            while peek("+") || peek("-") {
                let at = here
                let op: Arith = tokens[p].symbol == "+" ? .add : .subtract
                p += 1
                let link = Expression.Link(op: op, operand: try product(), offset: at)
                if head == nil { head = link } else { rest.append(link) }
            }
            guard let head else { return first }
            return Expression(.chain(first, Expression.Links(head: head, rest: rest)), at: head.offset)
        }

        mutating func product() throws -> Expression {
            let first = try unary()
            var head: Expression.Link?
            var rest: [Expression.Link] = []
            while peek("*") || peek("/") {
                let at = here
                let op: Arith = tokens[p].symbol == "*" ? .multiply : .divide
                p += 1
                let link = Expression.Link(op: op, operand: try unary(), offset: at)
                if head == nil { head = link } else { rest.append(link) }
            }
            guard let head else { return first }
            return Expression(.chain(first, Expression.Links(head: head, rest: rest)), at: head.offset)
        }

        mutating func unary() throws -> Expression {
            if peek("-") {
                let at = here
                p += 1
                try checkStack()
                return Expression(.negate(try unary()), at: at)
            }
            if peek("+") {
                p += 1
                try checkStack()
                return try unary()
            }
            return try postfix()
        }

        /// A primary and any `[k]` after it, each taking a part by place; tighter than anything else.
        mutating func postfix() throws -> Expression {
            var e = try primary()
            while peek("[") {
                let at = here
                p += 1
                let k = try expression()
                try expect("]")
                e = Expression(.index(e, k), at: at)
            }
            return e
        }

        mutating func primary() throws -> Expression {
            guard p < tokens.count else { throw Failure(offset: end, expected: "a number, a name or `(`") }
            let t = tokens[p]
            switch t.kind {
            case .number(let v):
                p += 1
                return Expression(.number(v), at: t.offset)
            case .name(let s):
                guard !Bingo.keywords.contains(s) else {
                    throw Failure(offset: t.offset, expected: "a number, a name or `(`, not the word `\(s)`")
                }
                p += 1
                guard peek("(") else { return Expression(.name(Symbol(s)), at: t.offset) }
                p += 1
                var args: [Expression] = []
                if !peek(")") {
                    args.append(try expression())
                    while peek(",") {
                        p += 1
                        args.append(try expression())
                    }
                }
                try expect(")")
                if s == "ago" || s == "at_time" {
                    guard args.count == 2 else {
                        throw Failure(offset: t.offset, expected: s == "ago"
                            ? "`ago(seconds, formula)` takes a number of seconds and a formula, as `ago(0.1, at('ball'))`"
                            : "`at_time(time, formula)` takes a time and a formula, as `at_time(drop, at('ball'))`")
                    }
                    return Expression(.moment(back: s == "ago", args[0], args[1]), at: t.offset)
                }
                if s == "sum", !ownSum, args.count == 3, case .name(let index) = args[0].kind {
                    let k = index.text
                    if Bingo.reserved.contains(k) {
                        throw Failure(offset: args[0].offset, expected: "an index of its own for `sum`: `\(k)` is one Bingo has")
                    }
                    return Expression(.total(k, 0, args[1], args[2]), at: t.offset)
                }
                // `list(k, count, formula)`, the form: no file has a `fn list`, which `define` refuses.
                if s == "list", args.count == 3, case .name(let index) = args[0].kind {
                    let k = index.text
                    if Bingo.reserved.contains(k) {
                        throw Failure(offset: args[0].offset, expected: "an index of its own for `list`: `\(k)` is one Bingo has")
                    }
                    return Expression(.gather(k, 0, args[1], args[2]), at: t.offset)
                }
                if s == "list" {
                    throw Failure(offset: t.offset, expected: "`list(k, count, formula)` takes an index's name, a count and a formula, as `list(k, 24, ring(k * 15))`")
                }
                return Expression(.call(Callee(s), args), at: t.offset)
            case .quoted(let s):
                p += 1
                return Expression(.quoted(s), at: t.offset)
            case .symbol("("):
                p += 1
                let v = try expression()
                try expect(")")
                return v
            case .symbol("["):
                p += 1
                var parts = [try expression()]
                while peek(",") {
                    p += 1
                    parts.append(try expression())
                }
                try expect("]")
                return Expression(parts.count == 2 ? .point(parts[0], parts[1]) : .list(parts), at: t.offset)
            case .symbol(let s):
                throw Failure(offset: t.offset, expected: "a number, a name or `(`, not `\(s)`")
            }
        }
    }

    /// The expression a value writes, read from the string as written: leading spaces, then `=`, then the
    /// expression. Offsets count from the start of `text`. `ownSum` is whether the file defines its own `fn sum`.
    /// With `template`, `$name` reads as the hole of a param a use moves in time (`Scope.liveParams`).
    static func expression(_ text: String, ownSum: Bool = false, template: Bool = false) throws -> Expression {
        try ParseMemo.shared.expression(text, ownSum: ownSum, template: template) {
            try parsed(text, ownSum: ownSum, template: template)
        }
    }

    /// `text` parsed afresh, which `expression` keeps in the process's `ParseMemo`.
    static func parsed(_ text: String, ownSum: Bool = false, template: Bool = false) throws -> Expression {
        let chars = Array(text)
        var start = 0
        while start < chars.count, chars[start] == " " || chars[start] == "\t" { start += 1 }
        guard start < chars.count, chars[start] == "=" else { throw Failure(offset: start, expected: "`=` to begin") }
        var parser = Parser(try tokens(chars, from: start + 1, template: template), end: chars.count)
        parser.ownSum = ownSum
        let e = try parser.expression()
        guard parser.atEnd else { throw Failure(offset: parser.here, expected: "an operator or the end") }
        return try e.resolved([])
    }

    /// Whether `text` reads as an expression, without working it out: what a typed field checks before it writes.
    /// With no file in hand, a text reads if it reads either way `sum(…)` may: as the total, or as a call of a file's
    /// own `fn sum`, so `sum(i, 2, 3)` is not refused where the file defines its `sum`.
    public static func parse(_ text: String) throws {
        do {
            _ = try expression(text)
        } catch {
            guard (try? expression(text, ownSum: true)) != nil else { throw error }
        }
    }

    /// `text` with each quoted name a reader reads given the name `renamed` says, its quote marks kept; nil when
    /// nothing changes. Only a reader's first value is a thing's name: a curve's name in `ease('back', f)` is left as it
    /// is, whatever the things are called. A name is renamed whole, or by the part before its first `/` (a cast member use's
    /// shape keeps its tail). The text is read by the evaluator's own tokenizer, so only a quoted name is touched; in
    /// a block, `block` reads each line only to its `#`, so a comment is never touched. A line that does not read is
    /// left as it is. With `shots`, the names are shots', so the one `shot_length` reads is a name too.
    public static func renamingQuoted(in text: String, block: Bool = false, shots: Bool = false, _ renamed: (String) -> String?) -> String? {
        func name(_ q: String) -> String? {
            if let new = renamed(q) { return new }
            guard let slash = q.firstIndex(of: "/"), let new = renamed(String(q[..<slash])) else { return nil }
            return new + q[slash...]
        }
        func line(_ s: String) -> String? {
            var chars = Array(s)
            var end = chars.count
            if block, let hash = Bingo.commentStart(chars) { end = hash }
            let start = !block && chars.first == "=" ? 1 : 0
            guard start <= end, let tokens = try? Bingo.tokens(Array(chars[..<end]), from: start) else { return nil }
            var changed = false
            for (k, t) in tokens.enumerated().reversed() {
                guard case .quoted(let q) = t.kind, k >= 2 else { continue }
                // The call the quoted value is a value of: back past any value before it to its `(`.
                var j = k - 1, depth = 0
                while j >= 0 {
                    if tokens[j].symbol == ")" { depth += 1 }
                    if tokens[j].symbol == "(" { if depth == 0 { break }; depth -= 1 }
                    j -= 1
                }
                guard j >= 1, let reader = tokens[j - 1].name else { continue }
                // A reader's first value is a name; a two-name reader's every quoted value is one.
                let first = j == k - 1
                guard ((Bingo.readers.contains(reader) || Bingo.velReaders.contains(reader) || Bingo.strikeReaders.contains(reader) || Bingo.outlineReaders.contains(reader) || Bingo.jointReaders.contains(reader) || (shots && reader == "shot_length")) && first) || Bingo.pairReaders.contains(reader),
                      let new = name(q), new != q else { continue }
                chars.replaceSubrange((t.offset + 1)..<(t.offset + 1 + q.count), with: Array(new))
                changed = true
            }
            return changed ? String(chars) : nil
        }
        guard block else { return line(text) }
        let lines = text.components(separatedBy: "\n")
        let out = lines.map { line($0) }
        guard out.contains(where: { $0 != nil }) else { return nil }
        return zip(lines, out).map { $1 ?? $0 }.joined(separator: "\n")
    }

    // MARK: - The block

    /// Where a line of a block starts its comment: its first `#` outside a quoted word, so a hex color is written
    /// in a `let` or a `fn` as it is in a formula (`'#e8a33d'`). Nil for a line with no comment.
    static func commentStart<Line: Collection>(_ line: Line) -> Line.Index? where Line.Element == Character {
        var quote: Character?
        for i in line.indices {
            let c = line[i]
            if let q = quote { if c == q { quote = nil } } else if c == "'" || c == "\"" { quote = c } else if c == "#" { return i }
        }
        return nil
    }

    /// A block's text with its comments taken out, each line kept: what is left is all a `$name` is read in.
    static func uncommented(_ block: String) -> String {
        block.components(separatedBy: "\n").map { line in commentStart(line).map { String(line[..<$0]) } ?? line }.joined(separator: "\n")
    }

    /// A file's `bingo` block, read: its `let`s and `fn`s, each with the line it was written on.
    public struct Program {
        struct Let {
            let name: String
            let body: Expression
            let line: Int
            /// The shared file it was read from (`bingo/geometry.bingo`), or nil for a file's own block.
            var source: String? = nil
        }

        struct Function {
            let name: String
            let params: [String]
            let body: Expression
            let line: Int
            /// The shared file it was read from, or nil for a file's own block.
            var source: String? = nil

            var signature: String { "\(name)(\(params.joined(separator: ", ")))" }
        }

        var lets: [String: Let] {
            get { letTable }
            set { letTable = newValue; letIndex = Program.index(newValue); reaches = nil }
        }
        var functions: [String: Function] {
            get { functionTable }
            set { functionTable = newValue; functionIndex = Program.index(newValue); reaches = nil }
        }
        private var letTable: [String: Let] = [:]
        private var functionTable: [String: Function] = [:]
        /// `l` set as the `let` called `name`, with its one entry of the index: setting `lets` remakes the whole
        /// index, so a program read a definition at a time through it remade the index once for every definition.
        mutating func setLet(_ name: String, _ l: Let) {
            letTable[name] = l
            letIndex[Symbol(name)] = l
            reaches = nil
        }
        /// `f` set as the `fn` called `name`, as `setLet` sets a `let`.
        mutating func setFunction(_ name: String, _ f: Function) {
            functionTable[name] = f
            functionIndex[Symbol(name)] = f
            reaches = nil
        }
        /// `lets` and `functions` by symbol, made again whenever either is set, so the evaluator reads no text.
        /// Each finds a name by its number (`SymbolMap`), never hashing it.
        private(set) var letIndex = SymbolMap<Let>()
        private(set) var functionIndex = SymbolMap<Function>()
        /// What each `let` and `fn` reads in all, itself and through every definition it reaches (`DefinitionReads.swift`),
        /// made once when the program is finished and read by every formula kept in it; nil until then, and again
        /// once a definition is set, so a program read before it is finished is walked as it stands.
        var reaches: Reaches? = nil { didSet { letInputs = nil; inputsMemo = nil } }
        /// What each `let` reads in all (`Bingo.Inputs`), by name: made where `reaches` is made (`keepInputs`),
        /// carried where it is carried (`carryInputs`) and dropped wherever it is set.
        var letInputs: [String: Inputs]? = nil
        /// What each formula kept in the program reads (`inputs(of:)`), shared by every program whose table of
        /// reaches is this one's: made where `reaches` is made, given by a template to every program it fills with the
        /// same holes left (`Template.program(for:)`), and dropped wherever `reaches` is set. Nil where there is none.
        var inputsMemo: InputsMemo? = nil

        static func index<T>(_ table: [String: T]) -> SymbolMap<T> {
            var out = SymbolMap<T>(minimumCapacity: table.count)
            for (name, v) in table { out[Symbol(name)] = v }
            return out
        }

        /// No block: no names of its own.
        public init() {}

        /// The block `text` read, refusing a name it may not take: one of `reserved` (the scene's beats), or one
        /// Bingo has already (`i`, `n`, `t`, `pose`, `pi`, `frame_w`, `frame_h`, a reader, a keyword). A built-in
        /// function's name is the file's own to take: its `let` or `fn` of that name is what its formulas get.
        public init(parsing text: String?, reserved: Set<String> = []) throws {
            try self.init(parsing: text, reserved: reserved, source: nil)
        }

        /// The lines `text` read as `init(parsing:reserved:)` does, each definition stamped with the shared file it
        /// came from (`bingo/geometry.bingo`), which a failure inside it then names in place of the block's line.
        public init(parsing text: String?, reserved: Set<String> = [], source: String?) throws {
            try self.init(parsing: text, reserved: reserved, source: source, template: false)
        }

        /// The lines `text` read, with `template` a cast member's block whose `$name`s are holes (`Bingo.Template`).
        init(parsing text: String?, reserved: Set<String>, source: String?, template: Bool) throws {
            guard let text else { return }
            let taken = reserved.union(Bingo.reserved)
            var definitions: [(line: Int, text: String)] = []
            for (k, raw) in text.components(separatedBy: "\n").enumerated() {
                var line = raw
                if let hash = Bingo.commentStart(line) { line = String(line[..<hash]) }
                while let last = line.last, last == " " || last == "\t" || last == "\r" { line.removeLast() }
                let trimmed = line.drop { $0 == " " || $0 == "\t" }
                guard !trimmed.isEmpty else { continue }
                let first = trimmed.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
                if first == "let" || first == "fn" {
                    definitions.append((k + 1, String(trimmed)))
                } else if definitions.isEmpty {
                    throw LivenError("\(Program.place(source)), line \(k + 1): `\(trimmed)`: a definition starts with `let` or `fn`")
                } else {
                    definitions[definitions.count - 1].text += "\n" + line
                }
            }
            // A file that defines its own `fn sum` keeps it: then `sum(…)` is a call in every definition, above or below.
            let ownSum = definitions.contains { d in
                guard let t = try? Bingo.tokens(Array(d.text), from: 0, template: template), t.count > 1 else { return false }
                return t[0].name == "fn" && t[1].name == "sum"
            }
            for d in definitions {
                do {
                    try define(d.text, line: d.line, taken: taken, ownSum: ownSum, source: source, template: template)
                } catch let f as Failure {
                    let shown = d.text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
                    throw LivenError("\(Program.place(source)), line \(d.line): `\(shown)`: \(f)")
                }
            }
            try checkNothingReadsItself()
            keepReaches()
        }

        /// Where a definition was written, as a failure names it: the `bingo` block, or a shared file.
        static func place(_ source: String?) -> String {
            source.map { "`\($0)`" } ?? "`bingo`"
        }

        /// Where a definition's line is, inside a failure: "the `bingo` block's line 3" or "bingo/geometry.bingo, line 3".
        static func line(_ line: Int, in source: String?) -> String {
            source.map { "\($0), line \(line)" } ?? "the `bingo` block's line \(line)"
        }

        /// This program with `shared`'s definitions added below its own: each shared `let` or `fn` joins where this
        /// program has no `let` or `fn` of that name and the name is not one of `names` (the scene's beats, which keep
        /// meaning what they say). The result is checked again, since a shared definition may read one of this
        /// program's.
        public func over(_ shared: Program, leaving names: Set<String> = []) throws -> Program {
            var out = self
            for (name, l) in shared.lets where !names.contains(name) && lets[name] == nil && functions[name] == nil {
                out.setLet(name, l)
            }
            for (name, f) in shared.functions where !names.contains(name) && lets[name] == nil && functions[name] == nil {
                out.setFunction(name, f)
            }
            try out.checkNothingReadsItself()
            if out.reaches == nil { out.keepReaches() }
            return out
        }

        /// Every name this program defines, its `let`s and `fn`s.
        var names: Set<String> { Set(lets.keys).union(functions.keys) }

        private mutating func define(_ text: String, line: Int, taken: Set<String>, ownSum: Bool, source: String?, template: Bool) throws {
            let chars = Array(text)
            let tokens = try Bingo.tokens(chars, from: 0, template: template)
            var parser = Parser(tokens, end: chars.count)
            parser.ownSum = ownSum
            let isFunction = parser.peekName("fn")
            parser.p += 1
            guard parser.p < tokens.count, let name = tokens[parser.p].name else {
                throw Failure(offset: parser.here, expected: "a name")
            }
            let nameAt = parser.here
            if isFunction, name == "list" {
                throw Failure(offset: nameAt, expected: "a name of its own: `list` is Bingo's form `list(k, count, formula)`")
            }
            if taken.contains(name) {
                throw Failure(offset: nameAt, expected: "a name of its own: `\(name)` is one Bingo or the movie already has")
            }
            if lets[name] != nil || functions[name] != nil {
                throw Failure(offset: nameAt, expected: "a name of its own: `\(name)` is defined above")
            }
            parser.p += 1
            var params: [String] = []
            if isFunction {
                try parser.expect("(")
                if !parser.peek(")") {
                    repeat {
                        if parser.peek(",") { parser.p += 1 }
                        guard parser.p < tokens.count, let param = tokens[parser.p].name else {
                            throw Failure(offset: parser.here, expected: "a parameter's name")
                        }
                        if Bingo.reserved.contains(param) {
                            throw Failure(offset: parser.here, expected: "a parameter's own name: `\(param)` is one Bingo has")
                        }
                        if params.contains(param) {
                            throw Failure(offset: parser.here, expected: "a parameter's own name: `\(param)` is given twice")
                        }
                        params.append(param)
                        parser.p += 1
                    } while parser.peek(",")
                }
                try parser.expect(")")
            }
            try parser.expect("=")
            let body = try parser.expression().resolved(isFunction ? params : [])
            guard parser.atEnd else { throw Failure(offset: parser.here, expected: "an operator or the end") }
            if isFunction {
                setFunction(name, Function(name: name, params: params, body: body, line: line, source: source))
            } else {
                setLet(name, Let(name: name, body: body, line: line, source: source))
            }
        }

        /// Refuses a `let` that reads itself, or a `fn` that calls itself, directly or through others: Bingo has no
        /// recursion, so everything it works out ends.
        func checkNothingReadsItself() throws {
            var edges: [String: [String]] = [:]
            for l in lets.values {
                var names = Set<String>(), calls = Set<String>()
                l.body.references(names: &names, calls: &calls)
                edges["let " + l.name] = names.filter { lets[$0] != nil }.map { "let " + $0 } + calls.filter { functions[$0] != nil }.map { "fn " + $0 }
            }
            for f in functions.values {
                var names = Set<String>(), calls = Set<String>()
                f.body.references(names: &names, calls: &calls)
                edges["fn " + f.name] = names.filter { lets[$0] != nil && !f.params.contains($0) }.map { "let " + $0 }
                    + calls.filter { functions[$0] != nil }.map { "fn " + $0 }
            }
            var done = Set<String>()
            func visit(_ node: String, _ path: [String]) throws {
                if let k = path.firstIndex(of: node) {
                    let loop = path[k...] + [node]
                    let (line, source) = node.hasPrefix("let ")
                        ? { let l = lets[String(node.dropFirst(4))]!; return (l.line, l.source) }()
                        : { let f = functions[String(node.dropFirst(3))]!; return (f.line, f.source) }()
                    let verb = node.hasPrefix("let ") ? "reads" : "calls"
                    let through = loop.count > 2 ? ", through " + loop.dropFirst().dropLast().map { "`\($0)`" }.joined(separator: ", ") : ""
                    throw LivenError("\(Program.place(source)), line \(line): `\(node)` \(verb) itself\(through): Bingo has no recursion")
                }
                guard !done.contains(node) else { return }
                for next in (edges[node] ?? []).sorted() { try visit(next, path + [node]) }
                done.insert(node)
            }
            for node in edges.keys.sorted() { try visit(node, []) }
        }
    }

    // MARK: - Working out

    /// What a name may mean where a value is worked out [P06]: the file's block, `i` and `n` under an `each`, the
    /// scene's beats, the frame's size, and for a cast member drawn alone a beat its host did not supply (`missing`).
    public struct Scope {
        public var program: Program { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        public var each: (i: Int, n: Int)?
        public var beats: [String: Double] { didSet { kept = [:]; frameLets = nil; keptToken = nil; beatIndex = Program.index(beats) } }
        /// `beats` by symbol.
        private(set) var beatIndex: SymbolMap<Double>
        public var frame: (w: Double, h: Double)? { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// A name nothing else gives, asked last; nil where it means nothing here.
        public var missing: ((String) -> Double?)?
        /// The frame a formula under `frame` is worked out in: its time, the acts' value for its key, and how the
        /// readers reach other things. Nil when the file is read, where `t`, `pose` and the readers are refused.
        var now: Now? = nil
        /// The lists the list functions read, by name: the scene's data, or a cast member's list params. A list is never a
        /// value; only `count`, `item`, `total`, `most`, `least` and `column` read one. A kept `let` may read one, so
        /// setting them drops what was kept.
        public var lists: [String: DataList] = [:] { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// The style a color word is read in, as a paint key reads it: a role of its palette, with the underlay's under it.
        /// Nil where no scene is read, where `mix` takes hex colors alone.
        public var style: Style? = nil { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// A movie's shots' lengths by name, which `shot_length` reads; nil for a scene with no shots.
        public var shots: [String: Double]? = nil { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// The light its formulas read, a scene's; nil on a panel, where the manner's fixed light is read
        /// (`SceneLight.panel(style:)`).
        public var light: SceneLight? = nil { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// A use's own `shine`, which `light_shine` reads before its light's; nil for every other scope.
        public var shine: Double? = nil { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// The jaunt of the thing a move is used on, which `jaunt()` reads in the move's arithmetic; nil for every
        /// other scope, where `jaunt()` is read off the scene in a frame.
        public var jaunt: Double? = nil { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// The material of the thing a move is used on, its weight its written mass where it writes one, which
        /// `trip_time` and `material('key')` read in the move's arithmetic; nil for every other scope, where it is
        /// read off the scene in a frame.
        public var material: Material? = nil { didSet { kept = [:]; frameLets = nil; keptToken = nil } }
        /// The light this scope's formulas read: its own, or the manner's fixed light.
        var lightRead: SceneLight { light ?? SceneLight.panel(style: style ?? Style()) }
        /// The value one of the light's names gives here.
        func lightValue(_ r: Reserved) -> Value? {
            switch r {
            case .lightFrom: let f = lightRead.from; return .point3(f.x, f.y, f.z)
            case .lightAmount: return .number(lightRead.amount)
            case .lightSky: return .word(lightRead.sky)
            case .lightShine: return .number(shine ?? lightRead.shine)
            default: return nil
            }
        }
        /// The values of the file's `let`s that cannot differ between two reads in this scope, each worked out once
        /// (`keepingLets()`); a `let` read outside a step formula takes its kept value. Emptied whenever an input it
        /// was worked out from is set, so it never outlives them.
        public internal(set) var kept: [Symbol: Value] {
            get { keptValues?.table ?? [:] }
            set { keptValues = newValue.isEmpty ? nil : KeptValues(newValue) }
        }
        /// `kept` and the same values by number (`SymbolMap`), which a read of a name looks in: set together behind
        /// one reference, nil while there are none, and carried whole from one scope to another (`keeping`), so the
        /// second table is made once a table and a copy of the scope retains one thing for both.
        var keptValues: KeptValues? = nil
        final class KeptValues {
            let table: [Symbol: Value]
            let index: SymbolMap<Value>
            init(_ table: [Symbol: Value]) {
                self.table = table
                index = SymbolMap(table)
            }
        }
        /// The `let`s worked out once for each moment rather than for the whole movie, those that read `t` and
        /// otherwise only what a kept `let` may (`Program.frameKeepable`); their values are kept for a pass under this
        /// token (`FrameLetMemo`). Dropped with `kept`, so a scope with no token keeps nothing for a moment.
        var frameLets: FrameLets? = nil
        /// The token every scope holding this very `kept` table carries, made by `keepingLets()` with it and dropped
        /// with it: the scopes that share one read the same program, beats, frame, lists, light and kept values, so
        /// their formulas share one flat program (`Bingo.Compiled`), made once and held by the token.
        var keptToken: KeptToken? = nil
        /// The params of a cast member's use that move in time, by name: a formula of the use reads each as the hole
        /// `$name`, a name whose value the frame gives (`Now.param`). Never an input of `kept`, which reads no such
        /// name; empty everywhere else.
        public var liveParams: Set<String> = []
        /// Whether a formula of this scope worked out where the file is read runs on the flat program its kept table
        /// holds (`Bingo.Compiled.load`): set for a cast member's use from the load's `BingoCompiling` switch, read
        /// on the loading thread (`Env.compiles`). False everywhere else, where the tree works every formula out.
        var flat = false
        /// Whether a call of a kept `fn` with numbers is answered from, and kept in, the token's table
        /// (`KeptToken.Answers`). False for a caller that reads no answer again, a grid's sampler: it keeps the
        /// token, and so the flat program, and keeps no call.
        var keepsCalls = true

        public init(program: Program = Program(), each: (i: Int, n: Int)? = nil, beats: [String: Double] = [:],
                    frame: (w: Double, h: Double)? = nil, missing: ((String) -> Double?)? = nil, lists: [String: DataList] = [:], style: Style? = nil) {
            self.program = program
            self.each = each
            self.beats = beats
            self.beatIndex = Program.index(beats)
            self.frame = frame
            self.missing = missing
            self.lists = lists
            self.style = style
        }

        /// The value names in scope, sorted, as a refusal of an unknown one lists them.
        public var names: [String] { names(params: []) }

        func names(params: [String]) -> [String] {
            var all = Set(params).union(program.lets.keys).union(beats.keys)
            all.insert("pi")
            if each != nil { all.formUnion(["i", "n"]) }
            if frame != nil { all.formUnion(["frame_w", "frame_h"]) }
            all.formUnion(["light_from", "light_amount", "light_sky", "light_shine"])
            if now != nil { all.formUnion(["t", "pose"]) }
            if now?.place != nil { all.insert("place") }
            if now?.param != nil { all.formUnion(liveParams.map { "$" + $0 }) }
            if let now { all.formUnion(now.names.keys) }
            return all.sorted()
        }
    }

    /// A frame, as a formula under `frame` reads it [P02].
    ///
    /// A frame lives for one working out and no longer. `Scene.runChain` hands its readers and moments closures that
    /// point at the actor and the formula where they stand, with no copy, so nothing may keep a `Now`, or a closure
    /// taken from one, past the evaluation it was made for.
    struct Now {
        /// The scene's time, in seconds.
        let t: Double
        /// The acts' value for the key the formula is written on; nil where it has none.
        let pose: Value?
        /// What a reader gives: where another thing stands, its size or tilt, when it lands or leaves.
        let read: (Read) throws -> Value
        /// The names a step formula reads beside these: `dt`, `place`, `velocity` and its thing's `state` values,
        /// each as it was at the step before. Empty for a `frame` formula.
        var names: [String: Value] = [:]
        /// Where the thing stands in this frame, in its group's space: for an `at` formula, its own `pose`; for a
        /// `size`, `tilt` or `opacity` formula, its place after its `at` formulas. Nil where nothing gives one, as a
        /// step formula, whose `place` is among `names`.
        var place: Value? = nil
        /// The same frame made at another time, which `ago` and `at_time` work their formula out in; nil where the
        /// caller cannot make one, and a moment is refused.
        var moment: ((Double) throws -> Now)? = nil
        /// Whether the formula is worked out strictly, as the load's sweep does: a `let` kept for a moment is kept
        /// apart for each, since the two read a beat a host did not give through different `missing`s.
        var strict = false
        /// The value of a param the use moves in time, `$name`, in this frame: given by the scene, which knows the
        /// thing being drawn and so its use. Nil where no scene gives one, as a `step` or `clock` formula's frame.
        var param: ((Symbol) throws -> Value)? = nil
        /// The use group whose params `param` gives, -1 for none: what a `let` kept for a moment is kept apart by.
        var use: Int = -1
    }

    /// A reader call as the scene is read, for the check that nothing reads itself: which reader, the name, the copy's
    /// expression, the `sum` its copy runs over, where it is written, and whether it is read inside `ago` or `at_time`.
    typealias Call = (what: String, name: String, copy: Expression?, over: Over?, offset: Int, moment: Bool)

    /// One reader call: `at('window-2')` is `what` `at`, `name` `window-2`, no copy.
    struct Read: Hashable {
        /// `at`, `size`, `tilt`, `land` or `leave`.
        let what: String
        let name: String
        /// The copy of an `each` it reads, from 0; nil for the thing itself.
        let copy: Int?
        let offset: Int
        /// The second thing a two-name reader reads, `hit` or `overlaps`, and its copy.
        var second: String? = nil
        var secondCopy: Int? = nil
        /// The share of the outline an `along` or `heading` reads, as written: a closed outline wraps it, an open one
        /// holds it from 0 to 1.
        var share: Double? = nil
        /// The point in depth a `joint_seen` reads in its part's space, `[x, y, z]`; nil for the joint itself.
        var local: [Double]? = nil
        /// The key of the material a `material` read reads, one of `Material.keys`; its `name` is empty for the
        /// thing the formula is on.
        var key: String? = nil
    }

    /// Every call whose value may differ from one time to the next with the same `pose` and `place`: the readers of
    /// another thing and the two moments. A formula that makes none and reads no `t` is `Kept.still`.
    static let timed: Set<String> = readers.union(outlineReaders).union(pairReaders).union(clocked).union(jointReaders).union(strikeReaders).union(velReaders)

    /// The calls whose value hangs on the clock itself rather than on another thing's pose: `world_vel`, a simulated
    /// thing's speed, the two pair readers, which read the simulation's record, and the two moments. A file's own
    /// `fn` of one of these names is counted as the call all the same, as `timed` counts it. The strike readers are
    /// not among them: what they give changes only from a strike until its give has eased away (`Scene.strikeStirs`).
    /// Nor are the speed readers, `vel` and `stretch`: what they give changes only while the thing they name moves
    /// and one short step after (`Scene.speedStirs`).
    static let clocked: Set<String> = ["world_vel", "hit", "overlaps", "ago", "at_time"]

    /// The five readers, each `reader(name)` or `reader(name, k)`.
    static let readers: Set<String> = ["at", "size", "tilt", "land", "leave"]

    /// The readers of bodies, which a file's own `let` or `fn` of the same name replaces [P10]. `hit` and
    /// `overlaps` read two things, each a quoted name with an optional copy.
    static let bodyReaders: Set<String> = ["vel", "world_vel", "hit", "overlaps", "impact", "squash", "stretch", "accel", "carry", "rolled"]
    /// The readers of a thing's speed: `vel`, a pair in the reader's space, `world_vel`, three numbers in the
    /// world's axes, y up, the pair of `world`, and `stretch`, the share of its size its material lengthens by at
    /// that speed (`Stretch.share`), and the three read from its speed over time: `accel`, its change of speed,
    /// `carry`, where its soft body carries on past its motion (`Carry.share`), and `rolled`, how far it has turned
    /// rolling.
    static let velReaders: Set<String> = ["vel", "world_vel", "stretch", "accel", "carry", "rolled"]
    /// The speed readers that answer for any thing, simulated or not: `vel` and `stretch`. Of a thing that is not
    /// simulated they compare its place a short step ago with its place now (`Stretch.step`), so they change only
    /// while it moves and that step after; `accel`, `carry` and `rolled` likewise, each for its own reach back in time
    /// (`Scene.speedReach`).
    static let speedReaders: Set<String> = ["vel", "stretch", "accel", "carry", "rolled"]
    /// The readers that, given no name, read the thing their formula is on: the speed and strike readers. `hang`,
    /// `jaunt` and `material` do too, as the fixed reads they are.
    static let ownReaders: Set<String> = ["vel", "stretch", "accel", "carry", "rolled", "impact", "squash"]

    /// The refusal of a reader given no name where its formula is on no thing: a camera's, a step's, a reach's or a
    /// look's, a `with` param's, or a move's arithmetic.
    static func readsOwnThing(_ what: String) -> String {
        "`\(what)()` reads the thing its formula is on, and this formula is on none: name the thing, as `\(what)('ball')`"
    }
    static let pairReaders: Set<String> = ["hit", "overlaps"]
    /// The readers of how a thing was struck, by the bake's record as `hit` is and by its acts' own strikes
    /// (`Scene.actStrikes`): `impact(name)`, the latest strike's `[when, speed, line]`, and `squash(name)`, the share
    /// its material gives after it (`Scene.strikeValue`).
    static let strikeReaders: Set<String> = ["impact", "squash"]

    /// The readers of an outline, `along('name', f)`, `heading('name', f)` and `length('name')`, each with an optional
    /// copy last. Like `vel`, a file's own `let` or `fn` of the same name replaces them, so a scene that chose the
    /// name `length` before Liven had the reader keeps its own.
    static let outlineReaders: Set<String> = ["along", "heading", "length"]

    /// The readers of a route, each `reader(d)`, the route of the use its thing is in, or `reader(name, d)`.
    static let routeReaders: Set<String> = ["route_at", "route_heading"]

    /// The readers of a joint of a use in depth, each `reader(name)`, and `joint_seen(name, p)` with a point of the
    /// part's space: its place in the world, where the camera draws it, its turn and its transform in the world. And
    /// `world(name)`, where any thing stands in the world, which of a part or a use in depth is its joint.
    static let jointReaders: Set<String> = ["joint", "joint_seen", "joint_turn", "joint_frame", "world"]

    /// Where an outline reader's copy is written among its values: after the share, or after the name for `length`.
    static func outlineCopyIndex(_ f: String) -> Int { f == "length" ? 1 : 2 }

    /// The two things a two-name reader's values name, each its quoted name and its copy's expression, as
    /// `hit('a', ka, 'b', kb)` writes them; nil where they are not two quoted names each with at most one copy.
    static func pair(_ args: [Expression]) -> [(name: String, copy: Expression?)]? {
        var out: [(name: String, copy: Expression?)] = []
        var k = 0
        while k < args.count {
            guard case .quoted(let name) = args[k].kind else { return nil }
            var copy: Expression?
            if k + 1 < args.count {
                if case .quoted = args[k + 1].kind {} else { copy = args[k + 1]; k += 1 }
            }
            out.append((name, copy))
            k += 1
        }
        return out.count == 2 ? out : nil
    }

    /// The largest count `sum` and `list` take: the whole numbers a `Double` counts exactly, past which a count is no
    /// longer one whole number. It is no budget: a count is held only to be a whole number of 0 or more.
    static let totalLimit = 9_007_199_254_740_992.0
    /// The fewest turns of a loop met on the tree walk that are handed to the flat program (`Context.flatLoop`),
    /// measured: making the program, its routine and its bare form costs about 5 µs where the evaluation has none
    /// yet, and a turn of the walk about 230 ns against under 100 flat, so 64 turns pay for it.
    static let flatLoopFloor = 64.0

    /// A read whose copy reads the index of a `sum` around it: the total's count, whether the copy is the index
    /// itself, and every index around the read, outermost first. The check that nothing reads itself counts the read
    /// as a read of the copies the index runs over.
    struct Over {
        let count: Expression
        let bare: Bool
        let indices: [String]
        /// Each index's slot, beside its name, for binding it where the copy is worked out alone.
        let slots: [Int]
    }

    /// Why a frame name is refused where the file is read: the pointer to `frame` [P01].
    static func readInEachFrame(_ what: String) -> String {
        "\(what) is read in each frame, so a formula that reads it is written under `frame`"
    }

    /// Why a param a use moves in time is refused where the file is read, `name` its hole `$name`.
    static func movingReadOnce(_ name: String) -> String {
        "`\(name)` is a param this use moves in time, and it is read here once, when the movie is read: read it in a `frame` formula, or in a `let` only `frame` formulas read"
    }

    /// A formula under `frame`, kept from when its file was read to be worked out in each frame: its text, parsed,
    /// with the scope it was read in (no `now`), the value's address, and where its names point when a group's
    /// `each` copied it (`renames`) or a cast member's use holds it (`namespace`).
    struct Kept {
        let text: String
        let expression: Expression
        /// Its scope, boxed once when the formula is kept: a copy of the formula, and each working of it on the tree,
        /// retains the one box rather than each of the scope's tables, which every worker of a load shares.
        let held: Context.Held
        var scope: Scope { _read { yield held.scope } }
        /// The value's address, `shape[3].frame.at`, for a refusal.
        let path: String
        let renames: [String: String]
        /// Set by a cast member's use, whose group holds the shapes its names read.
        var namespace: String?
        /// What the formula reads in all, itself and through every `let` and `fn` it reaches, joined once from the
        /// program's table when it is kept; each answer below is read off it.
        private(set) var inputs = Inputs()
        /// Its routine in its program's flat form (`Bingo.Compiled`), given when the scene is made to the formulas of
        /// a thing that does not rest; nil for one worked out on the tree alone.
        var flat: Compiled.Link? = nil
        /// A behavior's `during` window, in the thing's own time, where its use wrote `from` or `until`: the formula
        /// is worked out at its time held to it (`Scene.runChain`), and its time-stir is the window rather than the
        /// whole movie (`Scene.formulaStirs`). Nil for every other formula, and for a use at its defaults.
        var window: ClosedRange<Double>? = nil
        /// For a link of a behavior a named move brought as its carriage, the use of that move among its thing's
        /// (`MoveUse.tag`): its window is set from that use's acts once they are read (`Scene.holdCarriage`).
        var carrier: String? = nil
        /// For such a link, the behavior the move brought, by name.
        var carriage: String? = nil
        /// Whether the formula's value hangs on nothing but the `pose` and the `place` it is given: it reads no `t`,
        /// no other thing and no other moment, itself or through a `let` or `fn` it reads. Such a formula gives one
        /// value for one `pose` and `place` at every time, so it is kept for the whole movie (`Scene.stamped`).
        var still: Bool { inputs.still }
        /// Whether the formula reads `t`, another thing or another moment, itself or through a `let` or `fn` it reads.
        var readsTime: Bool { inputs.timed }
        /// Whether the formula reads the clock: `t`, or a call of `Bingo.clocked`, itself or through a `let` or `fn` it
        /// reads. Such a formula may change at any time, whatever else stands still.
        var readsClock: Bool { inputs.clock }
        /// Whether the formula reads the time and nothing else (`Inputs.timeAlone`): every thing that holds it gives
        /// one value at one time, worked out once a pass (`FrameLetMemo.alone`).
        var timeAlone: Bool { inputs.timeAlone }
        /// Whether the formula reads nothing that changes where or when it is read (`Inputs.readsNothing`).
        var readsNothing: Bool { inputs.readsNothing }
        /// The value of a formula that reads nothing, worked out once where the formula is kept (`fold()`), which a
        /// frame reads in its place where the load keeps frames (`Scene.keepsFrames`); nil for every other formula
        /// and for one that fails, which is worked out in each frame as before so its refusal is said where it was.
        private(set) var folded: Value? = nil
        /// Whether the formula reads the clock otherwise than through `t`: a call of `Bingo.clocked`, itself or
        /// through a `let` or `fn` it reads.
        var readsClockedCall: Bool { inputs.clockedCall }
        /// Whether the formula reads another thing's pose: a call of the five readers, which no `fn` replaces, or of an
        /// outline reader the program does not define itself, itself or through a `let` or `fn` it reads. Without
        /// `readsClock`, such a formula changes only where what it reads, or a group above it or above the reader,
        /// stirs (`Scene.stirs(of:)`). A formula that `readsTime` with neither calls only a file's own `along`,
        /// `heading` or `length`, whose bodies it reaches, and reads neither.
        var readsThings: Bool { inputs.things }
        /// Whether the formula calls `impact` or `squash`, which the program does not define itself, itself or through
        /// a `let` or `fn` it reads. Such a formula changes from each strike of the thing it names until its give has
        /// eased away, and nowhere else (`Scene.strikeStirs`).
        var readsStrikes: Bool { inputs.strikes }
        /// Whether the formula calls `vel` or `stretch`, which the program does not define itself, itself or through
        /// a `let` or `fn` it reads. Such a formula changes while the thing it names moves and a short step after,
        /// and nowhere else (`Scene.speedStirs`).
        var readsSpeeds: Bool { inputs.speeds }
        /// The params of its use that move in time which it reads, as `$name`, itself or through a `let` or `fn` it
        /// reads; by name, the `$` dropped. A formula that reads one is not `still`, but changes only as they do.
        var params: Set<String> { inputs.params }
        /// A number of its own, given once when the formula is kept and carried by every copy of it: two things that
        /// hold one formula kept once, as two uses of a cast member with the same params do, hold the same number,
        /// and a formula's value is kept under it (`Scene.stamped`).
        let id: Int
        private static let ids = NSLock()
        nonisolated(unsafe) private static var lastID = 0

        init(text: String, scope: Scope, path: String, renames: [String: String] = [:], namespace: String? = nil) throws {
            self.text = text
            self.expression = try Bingo.expression(text, ownSum: scope.program.functions["sum"] != nil, template: !scope.liveParams.isEmpty)
            self.held = Context.Held(scope)
            self.path = path
            self.renames = renames
            self.namespace = namespace
            Kept.ids.lock()
            Kept.lastID += 1
            self.id = Kept.lastID
            Kept.ids.unlock()
            // Only a call of `hit` the file does not define, or a moment, can make it read later; the walk decides
            // only for those, once, rather than at each read.
            self.inputs = scope.program.inputs(of: expression)
        }

        /// Works a formula that reads nothing out once, strictly, and keeps its value as `folded`. A strict value is
        /// the value a frame that is not strict gives too, since the two differ only where the strict one fails, and
        /// a failure keeps nothing. Anything but a failure of the formula, a stopped load among it, is thrown.
        mutating func fold() throws {
            guard folded == nil, readsNothing else { return }
            do {
                folded = try evaluate(t: 0, pose: nil, read: { _ in throw Failure(offset: 0, expected: "no reader in a formula that reads nothing") }, strict: true)
            } catch is Failure {
                folded = nil
            }
        }

        /// Every reader call the formula makes, in the formula and, once each, in the `let`s it reads and the `fn`s
        /// it calls (Spec S04): which reader, the name, the copy's expression, and where it is written. A copy that
        /// reads the index of a `sum` around it carries `over`: that total's count, whether the copy is the index
        /// itself, and every index around it, which the copy may read. A read inside `ago` or `at_time`'s formula,
        /// itself or through a `let` or `fn` read there, carries `moment`; a read in the moment's time does not.
        func reads() -> [Call] {
            // A still formula makes no reader's call: every reader is among `Bingo.timed`.
            if still { return [] }
            // Nor does one that calls no reader's name, itself or through what it reaches.
            if !callsReaders { return [] }
            var out: [Call] = []
            var seen = Set<String>()
            /// `totals`: the `sum`s around `e`, outermost first, each its index and count. A `let`'s or a `fn`'s
            /// body is walked with none, since an index is seen only inside its own formula. A `let` or `fn` is
            /// walked once now and once in a moment, since its reads are read each way.
            func walk(_ e: Expression, _ totals: [(index: String, count: Expression, slot: Int)], _ moment: Bool) {
                // Nested past what the stack holds, read no deeper: working it out refuses it in words.
                if Cores.stackLow() { return }
                let mark = moment ? " @" : ""
                switch e.kind {
                case .number, .quoted: break
                case .name(let s), .local(_, let s):
                    if !totals.contains(where: { $0.index == s.text }), let l = scope.program.lets[s.text], seen.insert("let " + s.text + mark).inserted { walk(l.body, [], moment) }
                case .reserved: break
                case .call(let callee, let args):
                    let f = callee.name
                    func over(_ copy: Expression?) -> Over? {
                        guard let copy else { return nil }
                        var names = Set<String>(), calls = Set<String>()
                        copy.references(names: &names, calls: &calls)
                        guard let inner = totals.last(where: { names.contains($0.index) }) else { return nil }
                        var bare = false
                        if case .local(_, let s) = copy.kind, s.text == inner.index { bare = true }
                        if case .name(let s) = copy.kind, s.text == inner.index { bare = true }
                        return Over(count: inner.count, bare: bare, indices: totals.map(\.index), slots: totals.map(\.slot))
                    }
                    if args.isEmpty, Bingo.ownReaders.contains(f), scope.program.functions[f] == nil {
                        // The thing the formula is on, named by none: its resolver gives it the formula's own thing.
                        out.append((f, "", nil, nil, e.offset, moment))
                    } else if Bingo.readers.contains(f) || ((Bingo.velReaders.contains(f) || Bingo.strikeReaders.contains(f)) && scope.program.functions[f] == nil), let first = args.first, case .quoted(let name) = first.kind {
                        let copy = args.count > 1 ? args[1] : nil
                        out.append((f, name, copy, over(copy), e.offset, moment))
                    } else if Bingo.jointReaders.contains(f), let first = args.first, case .quoted(let name) = first.kind {
                        out.append((f, name, nil, nil, e.offset, moment))
                    } else if Bingo.outlineReaders.contains(f), scope.program.functions[f] == nil, let first = args.first, case .quoted(let name) = first.kind {
                        let k = Bingo.outlineCopyIndex(f)
                        let copy = args.count > k ? args[k] : nil
                        out.append((f, name, copy, over(copy), e.offset, moment))
                    } else if Bingo.pairReaders.contains(f), scope.program.functions[f] == nil, let two = Bingo.pair(args) {
                        // Both things, one entry each and next to each other, so a check of the pair finds them together.
                        for thing in two { out.append((f, thing.name, thing.copy, over(thing.copy), e.offset, moment)) }
                    } else if let fn = scope.program.functions[f], seen.insert("fn " + f + mark).inserted {
                        walk(fn.body, [], moment)
                    }
                    for a in args { walk(a, totals, moment) }
                case .point(let a, let b), .index(let a, let b), .compare(_, let a, let b):
                    walk(a, totals, moment)
                    walk(b, totals, moment)
                case .chain(let first, let links):
                    walk(first, totals, moment)
                    for l in links { walk(l.operand, totals, moment) }
                case .list(let parts): for a in parts { walk(a, totals, moment) }
                case .negate(let a): walk(a, totals, moment)
                case .choose(let c, let a, let b):
                    walk(c, totals, moment)
                    walk(a, totals, moment)
                    walk(b, totals, moment)
                case .total(let k, let slot, let count, let body), .gather(let k, let slot, let count, let body):
                    walk(count, totals, moment)
                    walk(body, totals + [(k, count, slot)], moment)
                case .moment(_, let when, let body):
                    walk(when, totals, moment)
                    walk(body, totals, true)
                }
            }
            walk(expression, [], false)
            return out
        }

        /// Whether the formula reads `pose`, itself or through a `let` or `fn` it reads: a drag of the resting key
        /// moves what such a formula starts from [P09].
        var readsPose: Bool { inputs.pose }

        /// Whether the formula works anything out as of another moment, `ago` or `at_time`, itself or through a `let`
        /// or `fn` it reads.
        var readsMoment: Bool { !still && inputs.moment }
        /// Whether it calls any name `reads()` gives a call for, itself or through a `let` or `fn` it reads.
        var callsReaders: Bool { inputs.readers }
        /// Whether it calls `route_at` or `route_heading`, itself or through a `let` or `fn` it reads.
        var readsRoutes: Bool { inputs.routes }

        /// Whether the formula's value at a moment may hang on the simulation after it: it reads `hit`, when two
        /// things first touch in the whole scene, or works something out as of a moment that may be later than its
        /// own, with `at_time` or an `ago` whose seconds are not a plain number of 0 or more; itself or through a `let`
        /// or `fn` it reads. A scene with such a formula bakes to its end whatever moment is asked for.
        var readsLater: Bool { inputs.later }

        /// `readsLater` by a walk of the formula and every `let` and `fn` it reaches.
        func walkedLater() -> Bool {
            // A still formula calls neither `hit` nor a moment: both are among `Bingo.timed`.
            if still { return false }
            return scope.program.walkedLater(expression)
        }

        /// Whether the formula reads its thing's `place`, itself or through a `let` or `fn` it reads; a file's own
        /// `let place` is that `let`, not the thing's place.
        var readsPlace: Bool { inputs.place }

        /// Whether the formula reads a thing's material, itself or through a `let` or `fn` it reads: fixed for the movie,
        /// but its thing's own, so a still value of it is kept for that thing and shared with no other.
        var readsMaterial: Bool { inputs.material }

        /// Whether the formula reads `travel`, the travel of the use on a route its thing is in, itself or through a
        /// `let` or `fn` it reads: it changes where that use stirs, a group above its thing.
        var readsTravel: Bool { inputs.travel }

        /// What a kept formula reads, as the formula answers it: whether it is still, reads time, `pose`, `place` or
        /// another moment, and the params moving in time that it reads.
        struct Answers: Equatable {
            var still: Bool
            var readsTime: Bool
            var readsClock: Bool
            var readsThings: Bool
            var params: Set<String>
            var readsPose: Bool
            var readsPlace: Bool
            var readsMoment: Bool
            var readsLater: Bool
            var callsReaders: Bool
        }

        /// The answers this formula holds.
        var answers: Answers {
            Answers(still: still, readsTime: readsTime, readsClock: readsClock, readsThings: readsThings, params: params,
                    readsPose: readsPose, readsPlace: readsPlace, readsMoment: readsMoment, readsLater: readsLater, callsReaders: callsReaders)
        }

        /// The answers worked out by walking the formula and every `let` and `fn` it reaches, one walk a question:
        /// the reference the answers it holds are held equal to.
        func walkedAnswers() -> Answers {
            let time = walkedReads { names, calls in names.contains("t") || !calls.isDisjoint(with: Bingo.timed) }
            var params = Set<String>()
            _ = walkedReads { names, _ in
                for s in names where s.hasPrefix("$") { params.insert(String(s.dropFirst())) }
                return false
            }
            let still = !time && params.isEmpty
            return Answers(still: still, readsTime: time,
                           readsClock: walkedReads { names, calls in names.contains("t") || !calls.isDisjoint(with: Bingo.clocked) },
                           readsThings: walkedReads { _, calls in Inputs.callsThings(calls, program: scope.program) },
                           params: params,
                           readsPose: walkedReads { names, _ in names.contains("pose") },
                           readsPlace: scope.program.lets["place"] == nil && walkedReads { names, _ in names.contains("place") },
                           readsMoment: !still && walkedReads { _, calls in calls.contains("ago") || calls.contains("at_time") },
                           readsLater: !still && walkedLater(),
                           callsReaders: walkedReads { _, calls in !calls.isDisjoint(with: Inputs.readerNames) })
        }

        /// Whether `found` holds of the names and calls of the formula, or of a `let` or `fn` it reads: the walk of
        /// the formula and every definition it reaches, each body's names and calls taken anew.
        private func walkedReads(_ found: (Set<String>, Set<String>) -> Bool) -> Bool {
            var seen = Set<String>()
            func reads(_ e: Expression) -> Bool {
                var names = Set<String>(), calls = Set<String>()
                e.references(names: &names, calls: &calls)
                if found(names, calls) { return true }
                for s in names where scope.program.lets[s] != nil && seen.insert("let " + s).inserted {
                    if reads(scope.program.lets[s]!.body) { return true }
                }
                for f in calls where scope.program.functions[f] != nil && seen.insert("fn " + f).inserted {
                    if reads(scope.program.functions[f]!.body) { return true }
                }
                return false
            }
            return reads(expression)
        }

        /// The formula worked out at `t`, with `pose` the acts' value for its key. Strict is the load's sweep over
        /// every frame time, in the scope it was kept with; not strict is every draw, where a beat a cast member's host did
        /// not give is 0 and is recorded nowhere, since a draw may run on any thread [P14].
        /// `names` are a step formula's own names, read right after a function's parameters.
        /// `place` is the thing's place a `frame` formula reads as `place`, nil where it has none.
        /// `moment` makes the frame at another time, its `pose`, `read`, `names` and `place`, for `ago` and
        /// `at_time`; with none, a moment is refused.
        /// `momentTime` is the `t` a moment's formula sees at moment `u`, for a thing on a clock whose moments wrap;
        /// with none, it is `u`.
        /// `param` gives a moving param's value in this frame and `use` the use group it is of (`Now.param`, `Now.use`);
        /// `momentParam` gives a moment's, at the moment's time, nil where it has none.
        func evaluate(expression e: Expression? = nil, t: Double, pose: Value?, place: Value? = nil, read: @escaping (Read) throws -> Value, strict: Bool, names: [String: Value] = [:],
                      param: ((Symbol) throws -> Value)? = nil, use: Int = -1,
                      moment: ((Double) throws -> (pose: Value?, read: (Read) throws -> Value, names: [String: Value], place: Value?))? = nil,
                      momentParam: ((Double) -> ((Symbol) throws -> Value)?)? = nil,
                      momentTime: ((Double) -> Double)? = nil) throws -> Value {
            /// The frame at `t`, which can be made again at any other time, and that one again.
            func frame(_ t: Double, _ pose: Value?, _ read: @escaping (Read) throws -> Value, _ names: [String: Value], _ place: Value?,
                       _ param: ((Symbol) throws -> Value)?) -> Now {
                var now = Now(t: t, pose: pose, read: read, names: names, place: place)
                now.strict = strict
                now.param = param
                now.use = use
                if let moment {
                    now.moment = { u in
                        let m = try moment(u)
                        return frame(momentTime?(u) ?? u, m.pose, m.read, m.names, m.place, momentParam?(u))
                    }
                }
                return now
            }
            // The frame rides on the context, so the scope is read through its box and never copied.
            var context = Context(held: held)
            context.now = frame(t, pose, read, names, place, param)
            context.lenient = !strict
            return try context.value(e ?? expression)
        }
    }

    /// `text` (with its `=`) worked out in `scope`.
    public static func evaluate(_ text: String, in scope: Scope) throws -> Value {
        try evaluate(try expression(text, ownSum: scope.program.functions["sum"] != nil), in: scope)
    }

    /// `text` (with its `=`) worked out in the scope `held` holds, as `evaluate(_:in:)` works it out: a caller that
    /// works many formulas out in one scope boxes it once, where each `evaluate(_:in:)` copies the whole scope,
    /// retaining every one of its tables, which every worker of a load shares.
    static func evaluate(_ text: String, held: Context.Held) throws -> Value {
        let e = try expression(text, ownSum: held.scope.program.functions["sum"] != nil)
        let scope = held.scope
        if scope.flat, scope.now == nil, let token = scope.keptToken {
            if let v = token.compiled(scope).load(e, held) { return v }
        }
        var context = Context(held: held)
        return try context.value(e)
    }

    /// `e` worked out in `scope`, with each of `binding`'s locals bound at its slot as a `fn`'s parameters are: a
    /// formula written inside a `sum`, worked out alone with its indices given.
    static func evaluate(_ e: Expression, in scope: consuming Scope, binding: [(slot: Int, name: String, value: Value)] = []) throws -> Value {
        // Where the file is read, a formula of a scope that holds a flat program runs on it where it can.
        if scope.flat, binding.isEmpty, scope.now == nil, let token = scope.keptToken {
            let held = Context.Held(scope)
            if let v = token.compiled(held.scope).load(e, held) { return v }
            var context = Context(held: held)
            return try context.value(e)
        }
        var context = Context(scope: scope)
        if let top = binding.map(\.slot).max() {
            context.stack = Array(repeating: nil, count: top + 1)
            for b in binding { context.stack[b.slot] = b.value }
            context.rootNames = binding.map(\.name)
        }
        return try context.value(e)
    }

    /// What the evaluator carries: the scope, the locals of the `fn` or formula being worked out on one stack, and
    /// the `let`s and `fn`s it is inside, so a recursion that slipped the block's check still ends with a refusal.
    /// A call binds its values onto the stack and takes them off after, so working a formula out builds no table.
    struct Context {
        /// The scope, held once for a whole evaluation, so an inner context made for every `let` and `fn` it reaches
        /// retains one box and not each of the scope's tables. Those tables are shared by every use and every worker
        /// of a load, and their counts retained and released from many cores at once hold every core up.
        final class Held {
            let scope: Scope
            init(_ scope: consuming Scope) { self.scope = scope }
            /// The flat program a loop met on the tree hands its body to (`Context.flatLoop`): the one the scope's
            /// token holds, or one made for this scope the first time a loop asks, kept for the evaluation, which
            /// compiles only the `let`s its loops read. A kept formula's box is shared by every worker, so the one
            /// made is made under a lock, held inline so a box, made for every evaluation, allocates none.
            var loops: Compiled {
                if let token = scope.keptToken { return token.compiled(scope) }
                return made.withLock { made in
                    if let made { return made }
                    let c = Compiled(scope: scope, reached: true)
                    made = c
                    return c
                }
            }
            private let made = Mutex<Compiled?>(nil)
            /// The fewest turns that pay for handing a loop to `loops`: `Bingo.flatLoopFloor`, and one more for each
            /// `let` where the program is still to be made, which costs about a turn of the walk for each.
            var loopFloor: Double {
                if scope.keptToken != nil { return Bingo.flatLoopFloor }
                let known = made.withLock { $0 != nil }
                return known ? Bingo.flatLoopFloor : Bingo.flatLoopFloor + Double(scope.program.lets.count)
            }
        }
        var held: Held
        var scope: Scope { _read { yield held.scope } }
        /// The frame the formula is worked out in, carried apart from the scope so a frame costs no copy of it: the
        /// held scope's own where the context is made, and a moment's while `ago` or `at_time` works its formula out.
        var now: Now?
        /// Whether a name the scope's `missing` would answer reads 0, as a formula worked out leniently does.
        var lenient = false
        /// Every local bound so far, the current `fn`'s or formula's from `base`: a parameter at its slot, a `sum`'s
        /// index at its. Nil at a slot nothing bound, which a formula worked out alone may leave.
        var stack: [Value?] = []
        var base = 0
        /// The names a formula worked out alone was given its locals under, which a refusal of an unknown name lists
        /// at the formula's own level.
        var rootNames: [String] = []
        /// The names of the `sum` and `list` indices bound so far, the current `fn`'s or formula's from `indexBase`.
        var indexNames: [String] = []
        var indexBase = 0
        /// A `let` or `fn` being worked out.
        struct Active: Equatable {
            let fn: Bool
            let name: Symbol
        }
        /// The `let`s and `fn`s being worked out, outermost first.
        var active: [Active] = []
        /// How many of `active` the context was made with: the formula's own level.
        var rootDepth = 0
        /// Lists of values put back once read, for a call's values to be worked out into.
        var buffers: [[Value]] = []
        /// Where this thread's stack stops being worked into: a formula nested past it is refused in words, as the
        /// parser refuses one nested past its own.
        let stackFloor = Cores.stackFloor()

        /// `scope` is taken, not copied, where the caller's is a last use, as `Kept.evaluate`'s frame scope is.
        init(scope: consuming Scope, active: [Active] = []) {
            self.held = Held(scope)
            self.now = held.scope.now
            self.active = active
            self.rootDepth = active.count
        }

        /// A context over a scope already held.
        init(held: Held) {
            self.held = held
            self.now = held.scope.now
        }

        /// A list to work a call's values out into, empty.
        mutating func buffer() -> [Value] {
            buffers.popLast() ?? []
        }

        /// `values` put back to be used again.
        mutating func recycle(_ values: inout [Value]) {
            values.removeAll(keepingCapacity: true)
            buffers.append(values)
            values = []
        }

        /// The values of `args`, worked out in order.
        mutating func values(_ args: [Expression]) throws -> [Value] {
            var out = buffer()
            do {
                for a in args { out.append(try value(a)) }
            } catch {
                recycle(&out)
                throw error
            }
            return out
        }

        /// `body` worked out as the `let` or `fn` `entry`, with its locals its own from `mark` on the stack. The names
        /// of those locals are not carried: a refusal reads them off `entry` (`localNames`).
        mutating func inside<T>(_ entry: Active, from mark: Int, _ body: (inout Context) throws -> T) rethrows -> T {
            let outerBase = base, outerIndices = indexBase
            base = mark
            indexBase = indexNames.count
            active.append(entry)
            defer {
                base = outerBase
                indexBase = outerIndices
                active.removeLast()
            }
            return try body(&self)
        }

        /// The names of the current `fn`'s or formula's locals, as a refusal of an unknown name lists them: a `fn`'s
        /// parameters, or at a formula's own level the names it was given, and the indices bound around the read.
        /// Worked out only for the refusal.
        var localNames: [String] {
            var names: [String]
            if let entry = active.last, active.count > rootDepth {
                names = entry.fn ? (scope.program.functionIndex[entry.name]?.params ?? []) : []
            } else {
                names = rootNames
            }
            names.append(contentsOf: indexNames[indexBase...])
            return names
        }

        /// `v`, refused where any number in it is not finite. Static, and never a method of the context: a method's
        /// `self` is taken before its argument is worked out, so `finite(try call(…))` on a mutating call copied the
        /// whole context first, every table it carries retained and released again, a fifth of a sweep's busy time.
        static func finite(_ v: Value, at offset: Int) throws -> Value {
            switch v {
            case .number(let d) where !d.isFinite, .point(let d, _) where !d.isFinite, .point(_, let d) where !d.isFinite:
                throw Failure(offset: offset, expected: "a finite value: this gives \(v)")
            case .point3(let x, let y, let z) where !(x.isFinite && y.isFinite && z.isFinite):
                throw Failure(offset: offset, expected: "a finite value: this gives \(v)")
            case .turn(let q) where !(q.quaternion.real.isFinite && q.quaternion.imag.x.isFinite && q.quaternion.imag.y.isFinite && q.quaternion.imag.z.isFinite):
                throw Failure(offset: offset, expected: "a finite value: this gives a turn that is not")
            case .transform(let m) where !(0..<4).allSatisfy({ c in (0..<4).allSatisfy { m.matrix[c][$0].isFinite } }):
                throw Failure(offset: offset, expected: "a finite value: this gives a transform that is not")
            default: return v
            }
        }

        /// One step of a `chain`: `v` and the link's operand worked out, by its operator.
        mutating func step(_ v: inout Value, _ l: borrowing Expression.Link) throws {
            let w = try value(l.operand)
            // Two numbers, nearly every step, checked as a number is and with no value made between.
            if case .number(let x) = v, case .number(let y) = w {
                let r: Double
                switch l.op {
                case .add: r = x + y
                case .subtract: r = x - y
                case .multiply: r = x * y
                case .divide: r = x / y
                }
                guard r.isFinite else { throw Failure(offset: l.offset, expected: "a finite value: this gives \(Value.number(r))") }
                v = .number(r)
            } else {
                v = try Self.finite(try Bingo.arithmetic(l.op, v, w, at: l.offset), at: l.offset)
            }
        }

        mutating func number(_ e: Expression, _ what: String) throws -> Double {
            let v = try value(e)
            guard case .number(let d) = v else { throw Failure(offset: e.offset, expected: "a number for \(what), not \(v.kind) (\(v))") }
            return d
        }

        mutating func value(_ e: Expression) throws -> Value {
            if Cores.stackBelow(stackFloor) { throw Failure(offset: e.offset, expected: "a formula nested less deep: it is nested too deep to work out here") }
            switch e.kind {
            case .number(let d):
                return .number(d)
            case .name(let s):
                return try name(s, at: e.offset)
            case .local(let slot, let s):
                let at = base + slot
                if at < stack.count, let v = stack[at] { return v }
                return try name(s, at: e.offset)
            case .reserved(let r):
                return try reserved(r, at: e.offset)
            case .quoted(let s):
                return .word(s)
            case .point(let x, let y):
                let a = try value(x), b = try value(y)
                guard case .number(let u) = a, case .number(let v) = b else { return .list([a, b]) }
                return try Self.finite(.point(u, v), at: e.offset)
            case .list(let parts):
                // Three parts, nearly always a point in depth, make no list unless they are not three numbers.
                if parts.count == 3 {
                    let a = try value(parts[0]), b = try value(parts[1]), c = try value(parts[2])
                    if case .number(let x) = a, case .number(let y) = b, case .number(let z) = c {
                        return try Self.finite(.point3(x, y, z), at: e.offset)
                    }
                    return .list([a, b, c])
                }
                // Worked out straight into the list's own storage, packed as it goes, with no array of values between.
                var out = List()
                out.reserveCapacity(parts.count)
                for p in parts { out.append(try value(p)) }
                if out.count == 3, case .number(let x) = out[0], case .number(let y) = out[1], case .number(let z) = out[2] {
                    return try Self.finite(.point3(x, y, z), at: e.offset)
                }
                return .list(out)
            case .index(let v, let k):
                let whole = try value(v)
                // A point's parts are read off it, with no list made of them.
                let count: Int
                switch whole {
                case .list(let p): count = p.count
                case .point: count = 2
                case .point3: count = 3
                case .number, .word, .turn, .transform:
                    throw Failure(offset: e.offset, expected: "a list, a point or a point in three dimensions to take a part of, not \(whole.kind) (\(whole))")
                }
                let at = try number(k, "the part to take")
                guard at >= 0, at == at.rounded(), at < Double(count) else {
                    throw Failure(offset: k.offset, expected: "a whole number from 0 to \(count - 1) to take a part of \(whole.kind) (\(whole)), not \(CastMembers.written(at))")
                }
                switch whole {
                case .point(let x, let y): return .number(at == 0 ? x : y)
                case .point3(let x, let y, let z): return .number(at == 0 ? x : at == 1 ? y : z)
                case .list(let p): return p[Int(at)]
                default: preconditionFailure("only a list or a point is taken a part of")
                }
            case .negate(let a):
                switch try value(a) {
                case .number(let d): return .number(-d)
                case .point(let x, let y): return .point(-x, -y)
                case .point3(let x, let y, let z): return .point3(-x, -y, -z)
                case .word(let s): throw Failure(offset: e.offset, expected: "a number or a point to negate, not a word ('\(s)')")
                case .list: throw Failure(offset: e.offset, expected: Bingo.listTaken)
                case .turn, .transform: throw Failure(offset: e.offset, expected: "a number or a point to negate, not a turn or a transform: `inverse` undoes one")
                }
            case .chain(let first, let links):
                // Left to right, each step refused at its own operator, as a run of single operators was.
                // The run is read in place, never copied: a copy of each link retains its operand at every step, which
                // made a run of operators cost more than the single operators it replaced.
                var v = try value(first)
                try step(&v, links.head)
                try links.rest.withUnsafeBufferPointer { run in
                    for k in run.indices { try step(&v, run[k]) }
                }
                return v
            case .compare(let op, let a, let b):
                let lv = try value(a), rv = try value(b)
                // Two numbers, nearly every comparison, need none of the checks below.
                if case .number(let l) = lv, case .number(let r) = rv { return .number(op.holds(l, r) ? 1 : 0) }
                if case .list = lv { throw Failure(offset: e.offset, expected: Bingo.listTaken) }
                if case .list = rv { throw Failure(offset: e.offset, expected: Bingo.listTaken) }
                switch lv {
                case .turn, .transform: throw Failure(offset: e.offset, expected: "numbers for `\(op.text)`, not \(lv.kind): a turn or a transform is not compared")
                default: break
                }
                switch rv {
                case .turn, .transform: throw Failure(offset: e.offset, expected: "numbers for `\(op.text)`, not \(rv.kind): a turn or a transform is not compared")
                default: break
                }
                if case .word(let l) = lv, case .word(let r) = rv {
                    guard op == .equal || op == .notEqual else {
                        throw Failure(offset: e.offset, expected: "numbers for `\(op.text)`: words are compared by == and != alone")
                    }
                    return .number((l == r) == (op == .equal) ? 1 : 0)
                }
                if case .word = lv, case .number = rv { throw Failure(offset: e.offset, expected: "values of one kind for `\(op.text)`: a word cannot be compared with a number") }
                if case .word = lv, case .point = rv { throw Failure(offset: e.offset, expected: "values of one kind for `\(op.text)`: a word cannot be compared with a point") }
                if case .word = rv { throw Failure(offset: e.offset, expected: "values of one kind for `\(op.text)`: \(lv.kind) cannot be compared with a word") }
                guard case .number(let l) = lv else { throw Failure(offset: a.offset, expected: "a number for `\(op.text)`, not \(lv.kind) (\(lv))") }
                guard case .number(let r) = rv else { throw Failure(offset: b.offset, expected: "a number for `\(op.text)`, not \(rv.kind) (\(rv))") }
                return .number(op.holds(l, r) ? 1 : 0)
            case .choose(let c, let a, let b):
                let yes = try number(c, "`if`") != 0
                let taken = try value(yes ? a : b)
                try sameKind(taken, other: yes ? b : a, at: e.offset)
                return taken
            case .call(let f, let args):
                return try Self.finite(try call(f, args, at: e.offset), at: e.offset)
            case .total(let k, let slot, let count, let body):
                return try Self.finite(try total(k, slot, count, body, at: e.offset), at: e.offset)
            case .gather(let k, let slot, let count, let body):
                return try gathered(k, slot, count, body, at: e.offset)
            case .moment(let back, let when, let body):
                return try Self.finite(try moment(back, when, body, at: e.offset), at: e.offset)
            }
        }

        /// An `if`'s two branches give one kind. Only the branch taken is worked out; the other is judged by how it is
        /// written, never by working it out: beside a word it is refused where it is written in the shape of a number
        /// or a point (`Bingo.givesNumber`), and beside a number or a point where it is written in the shape of a word
        /// (`Bingo.givesWord`).
        mutating func sameKind(_ taken: Value, other: Expression, at offset: Int) throws {
            if case .word = taken {
                // Asked first with no program, which can only say yes more often, so the scope's is read rarely.
                if Bingo.givesNumber(other, nil), Bingo.givesNumber(other, scope.program) {
                    let kind = if case .point = other.kind { "a point" } else { "a number" }
                    throw Failure(offset: offset, expected: "branches of one kind for `if`: one gives a word, the other \(kind)")
                }
                return
            }
            if Bingo.givesWord(other, nil), Bingo.givesWord(other, scope.program) {
                throw Failure(offset: offset, expected: "branches of one kind for `if`: one gives \(taken.kind), the other a word")
            }
        }

        /// A name Bingo gives itself, read where Table T01 reads it. What can stand in for it is asked first, a step
        /// formula's own name of its text and a list's, and then the copy, the frame or `pi`; where none of those
        /// answers, the name is read in the whole order, which gives a beat, `missing` or the refusal as it did.
        mutating func reserved(_ r: Reserved, at offset: Int) throws -> Value {
            // The frame's fields are read where they stand: a copy of it retains each of its closures.
            if now?.names.isEmpty == false, now?.names[r.text] != nil { return try name(r.symbol, reserved: r, at: offset) }
            if !scope.lists.isEmpty, scope.lists[r.text] != nil { return try name(r.symbol, reserved: r, at: offset) }
            switch r {
            case .i: if let each = scope.each { return .number(Double(each.i)) }
            case .n: if let each = scope.each { return .number(Double(each.n)) }
            case .t: if let t = now?.t { return .number(t) }
            case .pose:
                if now != nil {
                    guard let pose = now?.pose else { throw Failure(offset: offset, expected: "`pose` is read only in a `frame` formula") }
                    return pose
                }
            case .pi, .frameW, .frameH:
                // No `let` takes one of these names, so a beat is the first thing that may.
                if let b = scope.beatIndex[r.symbol] { return .number(b) }
                if r == .pi { return .number(Double.pi) }
                if let frame = scope.frame { return .number(r == .frameW ? frame.w : frame.h) }
            case .lightFrom, .lightAmount, .lightSky, .lightShine:
                if let b = scope.beatIndex[r.symbol] { return .number(b) }
                if let v = scope.lightValue(r) { return v }
            }
            return try name(r.symbol, reserved: r, at: offset)
        }

        /// `symbol` read in Table T01's order. `reserved` is the name Bingo gives itself it is, if it is one: a free
        /// name of that text is parsed as its `.reserved` node, so only `reserved(_:at:)` passes one.
        mutating func name(_ symbol: Symbol, reserved: Reserved? = nil, at offset: Int) throws -> Value {
            let s = symbol.text
            // A step formula's own names are few and given by text; a `frame` formula has none.
            if now?.names.isEmpty == false, let v = now?.names[s] { return v }
            if let each = scope.each {
                if reserved == .i { return .number(Double(each.i)) }
                if reserved == .n { return .number(Double(each.n)) }
            }
            if !scope.lists.isEmpty, scope.lists[s] != nil, scope.program.letIndex[symbol] == nil {
                throw Failure(offset: offset, expected: Bingo.listRead("`\(s)`", s))
            }
            if now != nil {
                if reserved == .t, let t = now?.t { return .number(t) }
                if reserved == .pose {
                    guard let pose = now?.pose else { throw Failure(offset: offset, expected: "`pose` is read only in a `frame` formula") }
                    return pose
                }
            }
            // A param the use moves in time, left as its hole `$name`: its value is the frame's, which the scene gives.
            if symbol.hole {
                guard let now = now else {
                    throw Failure(offset: offset, expected: Bingo.movingReadOnce(s))
                }
                guard let param = now.param else {
                    throw Failure(offset: offset, expected: "`\(s)` is a param this use moves in time, and a `step` or `clock` formula does not read one")
                }
                return try param(symbol)
            }
            if let l = scope.program.letIndex[symbol] {
                // A `let` that cannot change in this scope was worked out once; a step formula, whose own names may
                // stand in for a `let` the kept value read, works every `let` out at its read.
                var frameKey: FrameLetMemo.Key?
                var memo: FrameLetMemo?
                var stampedKey: FrameLetMemo.StampedKey?
                var store: FrameLetMemo.Store?
                if now?.names.isEmpty ?? true {
                    if let v = scope.keptValues?.index[symbol] { return v }
                    // One that reads the time besides was worked out once for this moment in the pass, if it was.
                    if let lets = scope.frameLets, lets.lookup.contains(symbol), let nowT = now?.t, let nowStrict = now?.strict, let nowUse = now?.use,
                       let current = FrameLetMemo.current {
                        let key = FrameLetMemo.Key(lets: ObjectIdentifier(lets), name: symbol, t: nowT.bitPattern, strict: nowStrict, use: nowUse)
                        if let v = current.values[key] { return v }
                        current.hold(lets)
                        // Not yet in this pass: it may have been worked out in another, for the same stamp, where the
                        // scene stamps this scope's `let`s for this use at this very time (`LetStamps`), as it does
                        // for the frame it draws and never for a moment made from it.
                        if let stamps = current.stamps, stamps.lets == ObjectIdentifier(lets), stamps.use == nowUse,
                           nowT.bitPattern == current.stampLocal, let spans = stamps.spans[symbol],
                           case let stamp = spans.stamp(at: current.stampTime), stamp.outlivesPass {
                            let slot = FrameLetMemo.StampedKey(lets: ObjectIdentifier(lets), name: symbol, use: nowUse, stamp: stamp, strict: nowStrict)
                            if let known = stamps.store.get(slot) {
                                current.values[key] = known.value
                                return known.value
                            }
                            stampedKey = slot
                            store = stamps.store
                        }
                        frameKey = key
                        memo = current
                    }
                }
                let entry = Active(fn: false, name: symbol)
                guard !active.contains(entry) else {
                    throw Failure(offset: offset, expected: "`let \(s)` reads itself: Bingo has no recursion")
                }
                // A `let` is worked out where it is used, in the scope of that use, but not inside a `fn`'s parameters.
                do {
                    let v = try inside(entry, from: stack.count) { try $0.value(l.body) }
                    if let frameKey, let memo { memo.values[frameKey] = v }
                    if let stampedKey, let store, let lets = scope.frameLets { store.set(stampedKey, (lets, v)) }
                    return v
                } catch let f as Failure {
                    throw Failure(offset: offset, expected: "in `let \(s)` (\(Program.line(l.line, in: l.source))): \(f)")
                }
            }
            if let b = scope.beatIndex[symbol] { return .number(b) }
            // A thing's place is read after the file's own names and the beats, so a file that names `place` keeps it.
            if symbol == .place, let place = now?.place { return place }
            // The travel of the use on a route its thing is in, read off the scene, after the file's own names.
            if symbol == .travel, let now = now {
                do {
                    return try now.read(Read(what: "travel", name: "", copy: nil, offset: offset))
                } catch let failure as Failure {
                    throw Failure(offset: offset, expected: failure.expected)
                }
            }
            if let frame = scope.frame {
                if reserved == .frameW { return .number(frame.w) }
                if reserved == .frameH { return .number(frame.h) }
            }
            if reserved == .pi { return .number(Double.pi) }
            if let reserved, let v = scope.lightValue(reserved) { return v }
            // `t` and `pose` with no frame are refused before `missing` is asked, which in a cast member drawn alone would
            // read them as a beat its host did not give, worth 0 [P02].
            if reserved == .t || reserved == .pose { throw Failure(offset: offset, expected: Bingo.readInEachFrame("`\(s)`")) }
            if let missing = scope.missing, let v = lenient ? 0 : missing(s) { return .number(v) }
            let there = scope.names(params: localNames)
            throw Failure(offset: offset, expected: "`\(s)` is not a name here (there are: \(there.joined(separator: ", ")))")
        }

        mutating func call(_ callee: Callee, _ args: [Expression], at offset: Int) throws -> Value {
            let f = callee.name
            if case .reader = callee.kind { return try read(f, args, at: offset) }
            if case .joint = callee.kind { return try readJoint(f, args, at: offset) }
            if let fn = scope.program.functionIndex[callee.symbol] {
                let entry = Active(fn: true, name: callee.symbol)
                guard !active.contains(entry) else {
                    throw Failure(offset: offset, expected: "`fn \(f)` calls itself: Bingo has no recursion")
                }
                guard args.count == fn.params.count else {
                    throw Failure(offset: offset, expected: "`\(fn.signature)` takes \(fn.params.count) value\(fn.params.count == 1 ? "" : "s"), not \(args.count)")
                }
                // The values are worked out first, in the caller's frame, and then bound as the call's own locals.
                var bound = try values(args)
                // A `fn` that reads nothing a kept `let` may not, called with numbers, has one answer for every
                // scope that shares this kept table: worked out once and kept with it.
                var keptCall: KeptToken.Call? = nil
                if scope.keepsCalls, let token = scope.keptToken, scope.missing == nil, token.fnLookup.contains(callee.symbol) {
                    var numbers: [Double] = []
                    numbers.reserveCapacity(bound.count)
                    for v in bound { if case .number(let n) = v { numbers.append(n) } }
                    if numbers.count == bound.count {
                        let call = KeptToken.Call(fn: callee.symbol, numbers: numbers)
                        let asking = BingoProfile.on ? BingoProfile.local() : nil
                        let asked = asking?.enter(BingoProfile.keptAsk) ?? 0
                        let known = token.answer(call)
                        asking?.leave(BingoProfile.keptAsk, fn: false, asked)
                        if let answer = known {
                            recycle(&bound)
                            if BingoProfile.on { BingoProfile.local().keptAnswer(callee.symbol) }
                            return answer
                        }
                        keptCall = call
                    }
                }
                let mark = stack.count
                for v in bound { stack.append(v) }
                recycle(&bound)
                let profile = BingoProfile.on ? BingoProfile.local() : nil
                let started = profile?.enter(callee.symbol) ?? 0
                defer {
                    stack.removeLast(stack.count - mark)
                    profile?.leave(callee.symbol, fn: true, started)
                }
                do {
                    let answer = try inside(entry, from: mark) { try $0.value(fn.body) }
                    if let keptCall {
                        let stored = profile?.enter(BingoProfile.keptStore) ?? 0
                        scope.keptToken?.keep(answer, for: keptCall)
                        profile?.leave(BingoProfile.keptStore, fn: false, stored)
                    }
                    return answer
                } catch let failure as Failure {
                    throw Failure(offset: offset, expected: "in `fn \(fn.signature)` (\(Program.line(fn.line, in: fn.source))): \(failure)")
                }
            }
            let builtIn: Function
            switch callee.kind {
            case .reader: return try read(f, args, at: offset)
            case .list: return try listCall(f, args, at: offset)
            case .outline: return try readOutline(f, args, at: offset)
            case .ease: return try ease(args, at: offset)
            case .format: return try format(args, at: offset)
            case .shotLength: return try shotLength(args, at: offset)
            case .material: return try material(args, at: offset)
            case .jaunt: return try jaunt(args, at: offset)
            case .hang: return try hang(args, at: offset)
            case .tripTime: return try tripTime(args, at: offset)
            case .sum:
                throw Failure(offset: offset, expected: "`sum(k, count, formula)` takes an index's name, a count and a formula, as `sum(k, n, at('boid', k))`")
            case .pair: return try readPair(f, args, at: offset)
            case .vel: return try read(f, args, at: offset)
            case .route: return try readRoute(f, args, at: offset)
            case .joint: return try readJoint(f, args, at: offset)
            case .builtIn(let found): builtIn = found
            case .unknown:
                let there = (Array(scope.program.functions.keys) + Array(Bingo.functions.keys)).sorted()
                throw Failure(offset: offset, expected: "`\(f)` is not a function (there are: \(there.joined(separator: ", ")))")
            }
            var given = try values(args)
            let profile = BingoProfile.on ? BingoProfile.local() : nil
            let started = profile?.enter(callee.symbol) ?? 0
            defer {
                recycle(&given)
                profile?.leave(callee.symbol, fn: false, started)
            }
            do {
                // A common numeric built-in is called on its numeric body, with no list of numbers made; where its
                // values are not the kinds that body takes, or it would refuse them, the boxed call below answers.
                if let native = callee.native, !given.isEmpty {
                    let count = given.count
                    let quick = given.withUnsafeMutableBufferPointer { Compiled.Row.native(native, $0.baseAddress!, count) }
                    if let quick { return quick }
                }
                // Borrowed from the box: through the `scope` accessor the call took a copy of the whole scope.
                let box = held
                return try builtIn.apply(given, box.scope)
            } catch let refusal as Refusal {
                throw Failure(offset: offset, expected: "`\(builtIn.signature)` \(refusal.text)")
            }
        }

        /// `sum(k, count, formula)`: `formula` worked out with `k` bound from 0 to `count - 1`, as a parameter is, and
        /// the results added, all numbers or all points. `count` is worked out once, before the total starts, and is
        /// a whole number of 0 or more (`Bingo.totalLimit`); a count of 0 gives the number 0.
        mutating func total(_ k: String, _ slot: Int, _ count: Expression, _ body: Expression, at offset: Int) throws -> Value {
            let c = try number(count, "`sum`'s count")
            guard c >= 0, c <= Bingo.totalLimit, c == c.rounded() else {
                throw Failure(offset: count.offset, expected: "a whole number of 0 or more for `sum`'s count, not \(CastMembers.written(c))")
            }
            if let flat = flatLoop(slot, body, gather: false, count: c) { return flat }
            // The index is bound at its slot for the length of the total, and the stack and the names put back after.
            let mark = stack.count, at = base + slot
            indexNames.append(k)
            while stack.count <= at { stack.append(nil) }
            let before = stack[at]
            defer {
                stack[at] = before
                stack.removeLast(stack.count - mark)
                indexNames.removeLast()
            }
            var out: Value?
            for j in 0..<Int(c) {
                if LoadStop.due(j), LoadStop.stopping { throw LoadStopped() }
                stack[at] = .number(Double(j))
                let v = try value(body)
                if case .word = v {
                    throw Failure(offset: offset, expected: "numbers alone or points alone for `sum` to add: with `\(k)` at \(j) it gives a word")
                }
                switch (out, v) {
                case (nil, _): out = v
                case (.number(let a)?, .number(let b)): out = .number(a + b)
                case (.point(let ax, let ay)?, .point(let bx, let by)): out = .point(ax + bx, ay + by)
                case (.point3(let ax, let ay, let az)?, .point3(let bx, let by, let bz)): out = .point3(ax + bx, ay + by, az + bz)
                default:
                    throw Failure(offset: offset, expected: "numbers alone or points alone for `sum` to add: with `\(k)` at \(j) it gives \(v.kind), not \(out!.kind)")
                }
            }
            return out ?? .number(0)
        }

        /// A loop of `count` turns, its index at `slot`, worked out by the flat program wherever its body can be flat
        /// (`Compiled.loopRoutine`), with the locals below the index handed in as they stand: its value exactly as the
        /// walk below gives it, or nil, and the walk works it out, giving the value or the refusal in its words. A loop
        /// shorter than what making its program costs (`Held.loopFloor`) stays on the walk, and so does every loop
        /// where a test withholds compiling (`BingoCompiling.withheld`).
        mutating func flatLoop(_ slot: Int, _ body: Expression, gather: Bool, count c: Double) -> Value? {
            guard c >= held.loopFloor, stack.count >= base + slot, BingoCompiling.isOn else { return nil }
            let program = held.loops
            guard let routine = program.loopRoutine(slot: slot, body: body, gather: gather, locals: slot) else { return nil }
            let locals = stack[base ..< base + slot], box = held, lenient = lenient
            guard now != nil else { return program.runLoop(routine, slot: slot, body: body, gather: gather, locals, count: c, box, lenient: lenient) }
            // The frame lent to the loop's host by pointer, for the run alone.
            return withUnsafePointer(to: &now) { frame in
                program.runLoop(routine, slot: slot, body: body, gather: gather, locals, count: c, box, now: frame, lenient: lenient)
            }
        }

        /// `list(k, count, formula)`: `formula` worked out with `k` bound from 0 to `count - 1`, as `sum` binds it,
        /// and the values kept in order. What `[f(0), f(1), …]` written out gives: two numbers a point, three a
        /// point in depth and anything else a list. `count` is held as `sum`'s is.
        mutating func gathered(_ k: String, _ slot: Int, _ count: Expression, _ body: Expression, at offset: Int) throws -> Value {
            let c = try number(count, "`list`'s count")
            guard c >= 0, c <= Bingo.totalLimit, c == c.rounded() else {
                throw Failure(offset: count.offset, expected: "a whole number of 0 or more for `list`'s count, not \(CastMembers.written(c))")
            }
            if let flat = flatLoop(slot, body, gather: true, count: c) { return flat }
            let mark = stack.count, at = base + slot
            indexNames.append(k)
            while stack.count <= at { stack.append(nil) }
            let before = stack[at]
            defer {
                stack[at] = before
                stack.removeLast(stack.count - mark)
                indexNames.removeLast()
            }
            // Refused before anything is made where even a list of numbers would be past half the Mac's memory,
            // and again at the first item, which says how wide every item of a list of its kind is.
            if let refusal = Bingo.listTooLarge(count: c, width: 8) { throw Failure(offset: count.offset, expected: refusal) }
            var out = List()
            out.reserveCapacity(Int(c))
            for j in 0..<Int(c) {
                if LoadStop.due(j), LoadStop.stopping { throw LoadStopped() }
                stack[at] = .number(Double(j))
                let item = try value(body)
                if j == 0, let refusal = Bingo.listTooLarge(count: c, width: List.width(of: item)) {
                    throw Failure(offset: count.offset, expected: refusal)
                }
                out.append(item)
            }
            if out.count == 2, case .number(let x) = out[0], case .number(let y) = out[1] { return try Self.finite(.point(x, y), at: offset) }
            if out.count == 3, case .number(let x) = out[0], case .number(let y) = out[1], case .number(let z) = out[2] { return try Self.finite(.point3(x, y, z), at: offset) }
            return .list(out)
        }

        /// `ago(seconds, formula)` or `at_time(time, formula)`: the time worked out in the frame as it is, then
        /// `formula` worked out in the frame made at that moment, with the current `fn`'s parameters and the `sum`
        /// indices around it kept, since those are values already bound rather than readings of the frame.
        mutating func moment(_ back: Bool, _ when: Expression, _ body: Expression, at offset: Int) throws -> Value {
            let form = back ? "ago" : "at_time"
            guard let now = now, let shift = now.moment else {
                throw Failure(offset: offset, expected: Bingo.readInEachFrame("`\(form)(…)`"))
            }
            let x = try number(when, back ? "`ago`'s seconds" : "`at_time`'s time")
            let then: Now
            do {
                then = try shift(back ? now.t - x : x)
            } catch let failure as Failure {
                throw Failure(offset: offset, expected: failure.expected)
            } catch {
                throw Failure(offset: offset, expected: "\(error)")
            }
            // The same locals, read in the frame of that moment.
            var inner = self
            inner.now = then
            let v = try inner.value(body)
            if case .word = v {
                throw Failure(offset: offset, expected: "a number or a point from `\(form)`'s formula, not a word: `\(form)` takes no word")
            }
            return v
        }

        /// A list argument, read before any value is worked out, as `ease`'s curve is: a list's name, a `let` whose
        /// body is a list argument, or a `column(rows, 'field')` call; with what it is written as, for a refusal.
        /// Nil where `e` is none of those.
        mutating func list(_ e: Expression) throws -> (list: DataList, said: String)? {
            switch e.kind {
            case .local(let slot, _) where base + slot < stack.count && stack[base + slot] != nil:
                return nil
            case .name(let s), .local(_, let s):
                if let l = scope.program.letIndex[s] {
                    let entry = Active(fn: false, name: s)
                    guard !active.contains(entry) else { throw Failure(offset: e.offset, expected: "`let \(s.text)` reads itself: Bingo has no recursion") }
                    guard let found = try inside(entry, from: stack.count, { try $0.list(l.body) }) else { return nil }
                    return (found.list, s.text)
                }
                return scope.lists[s.text].map { ($0, s.text) }
            case .call(let c, let args) where c.symbol == .column && scope.program.functionIndex[.column] == nil:
                return try column(args, at: e.offset)
            default:
                return nil
            }
        }

        /// `column(rows, 'field')`: the list of one field of every row.
        mutating func column(_ args: [Expression], at offset: Int) throws -> (list: DataList, said: String) {
            let signature = Bingo.functions["column"]!.signature
            guard args.count == 2, case .quoted(let field) = args[1].kind else {
                throw Failure(offset: offset, expected: "`\(signature)` takes rows and a field's name in quotes, as `column(team, 'score')`")
            }
            guard let (rows, said) = try list(args[0]) else {
                throw Failure(offset: args[0].offset, expected: "`\(signature)` takes rows by their name, as `column(team, 'score')`")
            }
            guard rows.kind == .rows else {
                throw Failure(offset: offset, expected: "`\(signature)` takes rows: `\(said)` is a list of \(rows.kind?.rawValue ?? "nothing")")
            }
            guard rows.fields.contains(field) else {
                throw Failure(offset: offset, expected: "`\(signature)`: `\(said)` has no field `\(field)` (it has: \(rows.fields.joined(separator: ", ")))")
            }
            let items = rows.rows.map { $0[field]! }
            if let first = items.first, let other = items.firstIndex(where: { $0.kind != first.kind }) {
                throw Failure(offset: offset, expected: "`\(signature)`: the field `\(field)` of `\(said)` is \(first.said) in row 0 and \(items[other].said) in row \(other)")
            }
            return (DataList(items: items), "column(\(said), '\(field)')")
        }

        /// `count`, `item`, `total`, `most`, `least` and `column`: a list's own functions, whose first value is a
        /// list, read by `list(_:)` rather than worked out.
        mutating func listCall(_ f: String, _ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions[f]!.signature
            if f == "column" {
                let (_, said) = try column(args, at: offset)
                throw Failure(offset: offset, expected: Bingo.listRead("`\(said)`", nil))
            }
            let want = f == "item" ? 2 : 1
            let named = args.count == want ? try list(args[0]) : nil
            if named == nil, want == 1, let worked = try? value(args[0]) {
                // A list worked out of two or three numbers is a point, as `[a, b]` written out is: read as its numbers.
                switch worked {
                case .list(let values): return try workedListCall(f, values, signature: signature, at: offset)
                case .point(let x, let y): return try workedListCall(f, [.number(x), .number(y)], signature: signature, at: offset)
                case .point3(let x, let y, let z): return try workedListCall(f, [.number(x), .number(y), .number(z)], signature: signature, at: offset)
                default: break
                }
            }
            guard let (list, said) = named else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a list's name, as `\(f)(team\(f == "item" ? ", 0" : ""))`, or `column(team, 'score')`")
            }
            func numbers() throws -> [Double] {
                guard list.kind == .numbers || list.kind == nil else {
                    throw Failure(offset: offset, expected: "`\(signature)` takes a list of numbers: `\(said)` is a list of \(list.kind!.rawValue)")
                }
                return list.items.compactMap { if case .number(let x) = $0 { return x } else { return nil } }
            }
            switch f {
            case "count":
                return .number(Double(list.count))
            case "item":
                switch list.kind {
                case .words?: throw Failure(offset: offset, expected: "`\(signature)`: `\(said)` is a list of words, and a word is not a value: it reaches a text as `$item` or `$field`")
                case .rows?: throw Failure(offset: offset, expected: "`\(signature)`: `\(said)` is rows, and a row is not a value: `column(\(said), '\(list.fields.first ?? "field")')` is a list of one field")
                default: break
                }
                let k = try number(args[1], "the item `item` reads")
                guard k >= 0, k == k.rounded(), k < Double(list.count) else {
                    let range = list.count == 0 ? "`\(said)` is empty" : "a whole number from 0 to \(list.count - 1)"
                    throw Failure(offset: args[1].offset, expected: "`\(signature)` takes \(range), not \(CastMembers.written(k))")
                }
                switch list.items[Int(k)] {
                case .number(let x): return .number(x)
                case .point(let x, let y): return .point(x, y)
                case .word: fatalError("a list of words is refused above")
                }
            case "total":
                return .number(try numbers().reduce(0, +))
            default:
                let n = try numbers()
                guard !n.isEmpty else { throw Failure(offset: offset, expected: "`\(signature)`: `\(said)` is empty, so it has no \(f == "most" ? "greatest" : "least")") }
                return .number(f == "most" ? n.max()! : n.min()!)
            }
        }

        /// `count`, `total`, `most` and `least` of a list worked out, as `most(list(k, 24, depth(k)))`, or held by a
        /// `let`: read as a data list of numbers is, so a formula takes the greatest of a search with no list's name.
        func workedListCall(_ f: String, _ values: List, signature: String, at offset: Int) throws -> Value {
            if f == "count" { return .number(Double(values.count)) }
            // A list held packed as numbers is read as its doubles, with no value made of each.
            if case .numbers(let numbers) = values.storage {
                if f == "total" { return .number(numbers.reduce(0, +)) }
                guard !numbers.isEmpty else {
                    throw Failure(offset: offset, expected: "`\(signature)`: the list worked out is empty, so it has no \(f == "most" ? "greatest" : "least")")
                }
                return .number(f == "most" ? numbers.max()! : numbers.min()!)
            }
            let numbers: [Double] = try values.map {
                guard case .number(let x) = $0 else {
                    throw Failure(offset: offset, expected: "`\(signature)` takes a list of numbers: the list worked out holds \($0.kind)")
                }
                return x
            }
            if f == "total" { return .number(numbers.reduce(0, +)) }
            guard !numbers.isEmpty else {
                throw Failure(offset: offset, expected: "`\(signature)`: the list worked out is empty, so it has no \(f == "most" ? "greatest" : "least")")
            }
            return .number(f == "most" ? numbers.max()! : numbers.min()!)
        }

        /// `ease('name', f)`: the named curve's value at `f`, held from 0 to 1 as an act's time is. Its first value is
        /// a curve's name in quotes, which no other value may be, so it is read here rather than worked out; it needs
        /// no frame, so a file's `=` may ease as a `frame` formula may.
        mutating func ease(_ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions["ease"]!.signature
            guard args.count == 2, case .quoted(let name) = args[0].kind else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a curve's name in quotes and a number, as `ease('out-cubic', f)`")
            }
            guard let curve = Curve.named(name) else {
                throw Failure(offset: offset, expected: "`\(signature)`: no curve `\(name)` (there are: \(Curve.names.joined(separator: ", ")))")
            }
            guard case .number(let f) = try value(args[1]) else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a curve's name in quotes and a number, not a point")
            }
            return .number(curve.value(f))
        }

        /// `material('name', 'key')`: the number `key` of the thing `name`'s material, the one the scene's readers use:
        /// its written `bounce`, `friction` or `mass` where it writes one, else its material's, else the value a key
        /// left out has. `material('key')` reads the thing the formula is on. Read through the frame's reader, which
        /// knows the things; outside a frame it is refused.
        mutating func material(_ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions["material"]!.signature
            var quoted: [String] = []
            for a in args {
                guard case .quoted(let q) = a.kind else { quoted = []; break }
                quoted.append(q)
            }
            guard (1...2).contains(quoted.count), quoted.count == args.count else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a thing's name and a key in quotes, as `material('ball', 'bounce')`, or a key alone for the thing it is on, as `material('give')`")
            }
            let key = quoted.last!
            guard Material.keys.contains(key) else {
                throw Failure(offset: offset, expected: "`\(signature)`: no key `\(key)` (a material's keys are \(Material.keys.joined(separator: ", ")))")
            }
            guard let now = now else {
                // A move's arithmetic is worked out before any frame, for the thing the move is used on.
                if scope.jaunt != nil, quoted.count == 1, let value = (scope.material ?? Material.neutral)[key] { return .number(value) }
                throw Failure(offset: offset, expected: "`\(signature)` reads the material of a thing in the scene, so it is read in a `frame` or `step` formula, or with a key alone in a move's or a gesture's arithmetic")
            }
            return try now.read(Read(what: "material", name: quoted.count == 2 ? quoted[0] : "", copy: nil, offset: offset, key: key))
        }

        /// `jaunt('name')`: how far past true the thing `name` moves, from 0 to 2, fixed for the movie. `jaunt()` reads
        /// the thing the formula is on: in a frame through the frame's reader, and in a move's arithmetic, which is
        /// worked out before any frame, the jaunt of the thing the move is used on, which its scope carries.
        mutating func jaunt(_ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions["jaunt"]!.signature
            var quoted: [String] = []
            for a in args {
                guard case .quoted(let q) = a.kind else { quoted = []; break }
                quoted.append(q)
            }
            guard args.count <= 1, quoted.count == args.count else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a thing's name in quotes, as `jaunt('ball')`, or nothing for the thing it is on, as `jaunt()`")
            }
            if let now = now {
                return try now.read(Read(what: "jaunt", name: quoted.first ?? "", copy: nil, offset: offset))
            }
            if quoted.isEmpty, let own = scope.jaunt { return .number(own) }
            throw Failure(offset: offset, expected: "`\(signature)` reads the jaunt of a thing in the scene, so it is read in a `frame` or `step` formula, or as `jaunt()` in a move's or a gesture's arithmetic")
        }

        /// `hang('name')`: which way the thing `name` hangs from its pivot at rest, fixed for the movie; `hang()` reads
        /// the thing the formula is on. Read through the frame's reader, which knows the things.
        mutating func hang(_ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions["hang"]!.signature
            var quoted: [String] = []
            for a in args {
                guard case .quoted(let q) = a.kind else { quoted = []; break }
                quoted.append(q)
            }
            guard args.count <= 1, quoted.count == args.count else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a thing's name in quotes, as `hang('arm')`, or nothing for the thing it is on, as `hang()`")
            }
            guard let now = now else {
                throw Failure(offset: offset, expected: "`\(signature)` reads how a thing in the scene stands at rest, so it is read in a `frame` formula")
            }
            return try now.read(Read(what: "hang", name: quoted.first ?? "", copy: nil, offset: offset))
        }

        /// `trip_time(dur, distance)`: how long a trip of `distance` px takes the thing it is on, by the law of timing
        /// (`Jaunt.tripTime`), from its jaunt and its material's weight, fixed for the movie. In a frame both are read
        /// off the scene; in a move's arithmetic, worked out before any frame, they are the scope's.
        mutating func tripTime(_ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions["trip_time"]!.signature
            guard args.count == 2 else {
                throw Failure(offset: offset, expected: "`\(signature)` takes the seconds a 600 px trip takes and the trip's length in px, as `trip_time(0.6, 400)`")
            }
            let dur = try number(args[0], "`\(signature)`'s `dur`")
            let distance = try number(args[1], "`\(signature)`'s `distance`")
            guard dur.isFinite, dur > 0 else { throw Failure(offset: args[0].offset, expected: "`\(signature)`'s `dur` is seconds, more than 0, not \(dur)") }
            guard distance.isFinite, distance >= 0 else { throw Failure(offset: args[1].offset, expected: "`\(signature)`'s `distance` is px, 0 or more, not \(distance)") }
            let jaunt: Double, weight: Double
            if let now = now {
                guard case .number(let j) = try now.read(Read(what: "jaunt", name: "", copy: nil, offset: offset)),
                      case .number(let w) = try now.read(Read(what: "material", name: "", copy: nil, offset: offset, key: "weight")) else {
                    throw Failure(offset: offset, expected: "`\(signature)` reads the thing it is on, and gave no number")
                }
                (jaunt, weight) = (j, w)
            } else if let j = scope.jaunt {
                (jaunt, weight) = (j, (scope.material ?? Material.neutral).weight)
            } else {
                throw Failure(offset: offset, expected: "`\(signature)` reads the jaunt and the material of the thing it is on, so it is read in a `frame` or `step` formula, or in a move's arithmetic")
            }
            return .number(Jaunt.tripTime(dur: dur, distance: distance, weight: weight, jaunt: jaunt))
        }

        /// `shot_length('name')`: the length in seconds of a movie's shot. Its value is a shot's name in quotes,
        /// read as `ease`'s curve is; a scene with no shots, and a name that is no shot, are refused.
        mutating func shotLength(_ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions["shot_length"]!.signature
            guard args.count == 1, case .quoted(let name) = args[0].kind else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a shot's name in quotes, as `shot_length('intro')`")
            }
            guard let shots = scope.shots else {
                throw Failure(offset: offset, expected: "`\(signature)` reads a movie's shots, and this movie has no `[shot.<name>]`")
            }
            guard let length = shots[name] else {
                throw Failure(offset: offset, expected: "`\(signature)`: no shot `\(name)` (there are: \(shots.keys.sorted().joined(separator: ", ")))")
            }
            return .number(length)
        }

        /// `format(x, 'name')`: the number `x` written as a word in the format `name` names. The name is in quotes and
        /// read here, before any value is worked out, as `ease`'s curve is.
        mutating func format(_ args: [Expression], at offset: Int) throws -> Value {
            let signature = Bingo.functions["format"]!.signature
            let names = Bingo.formats.map { "`\($0)`" }.joined(separator: ", ")
            guard args.count == 2, case .quoted(let name) = args[1].kind else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a number and a format's name in quotes, as `format(score, 'count')` (the names: \(names))")
            }
            guard Bingo.formats.contains(name) else {
                throw Failure(offset: offset, expected: "`\(signature)`: no format `\(name)` (there are: \(names))")
            }
            let v = try value(args[0])
            guard case .number(let x) = v else {
                throw Failure(offset: offset, expected: "`\(signature)` takes a number to write, not \(v.kind) (\(v))")
            }
            return .word(Bingo.formatted(x, name))
        }

        /// A two-name reader's call, `hit('a', 'b')` or `overlaps('a', ka, 'b', kb)`, checked and handed to the frame's
        /// `read` with both things.
        mutating func readPair(_ f: String, _ args: [Expression], at offset: Int) throws -> Value {
            guard let two = Bingo.pair(args), !two.contains(where: { $0.name.isEmpty }) else {
                throw Failure(offset: offset, expected: "`\(f)('a', ka, 'b', kb)` takes two things' names in quotes, each with an optional copy, as `\(f)('ball', 'floor')`")
            }
            guard let now = now else { throw Failure(offset: offset, expected: Bingo.readInEachFrame("`\(f)(…)`")) }
            var copies: [Int?] = []
            for thing in two {
                guard let e = thing.copy else { copies.append(nil); continue }
                let k = try number(e, "the copy `\(f)` reads")
                guard k >= 0, k == k.rounded() else {
                    throw Failure(offset: e.offset, expected: "a copy that is a whole number from 0, not \(CastMembers.written(k))")
                }
                copies.append(Int(k))
            }
            do {
                return try now.read(Read(what: f, name: two[0].name, copy: copies[0], offset: offset, second: two[1].name, secondCopy: copies[1]))
            } catch let failure as Failure {
                throw Failure(offset: offset, expected: failure.expected)
            } catch {
                throw Failure(offset: offset, expected: "\(error)")
            }
        }

        /// A reader's call, `at('x')` or `at('x', k)`, checked and handed to the frame's `read` (Spec S02).
        mutating func read(_ f: String, _ args: [Expression], at offset: Int) throws -> Value {
            // A speed or strike reader given no value reads the thing its formula is on, which the frame's `read`
            // knows; outside a frame there is none.
            if args.isEmpty, Bingo.ownReaders.contains(f) {
                guard let now = now else { throw Failure(offset: offset, expected: Bingo.readsOwnThing(f)) }
                do {
                    return try now.read(Read(what: f, name: "", copy: nil, offset: offset))
                } catch let failure as Failure {
                    throw Failure(offset: offset, expected: failure.expected)
                } catch {
                    throw Failure(offset: offset, expected: "\(error)")
                }
            }
            guard let first = args.first, case .quoted(let name) = first.kind, !name.isEmpty else {
                throw Failure(offset: offset, expected: Bingo.ownReaders.contains(f)
                    ? "`\(f)(name)` takes a thing's name in quotes first, as `\(f)('flash')`, or nothing for the thing it is on, as `\(f)()`"
                    : "`\(f)(name)` takes a thing's name in quotes first, as `\(f)('flash')`")
            }
            guard args.count <= 2 else {
                throw Failure(offset: offset, expected: "`\(f)(name, k)` takes a name and at most a copy, not \(args.count) values")
            }
            guard let now = now else { throw Failure(offset: offset, expected: Bingo.readInEachFrame("`\(f)(…)`")) }
            var copy: Int?
            if args.count == 2 {
                let k = try number(args[1], "the copy `\(f)` reads")
                guard k >= 0, k == k.rounded() else {
                    throw Failure(offset: args[1].offset, expected: "a copy that is a whole number from 0, not \(CastMembers.written(k))")
                }
                copy = Int(k)
            }
            do {
                return try now.read(Read(what: f, name: name, copy: copy, offset: offset))
            } catch let failure as Failure {
                throw Failure(offset: offset, expected: failure.expected)
            } catch {
                throw Failure(offset: offset, expected: "\(error)")
            }
        }

        /// `joint(name)`, `joint_seen(name)` or `joint_seen(name, p)`, `joint_turn(name)` or `joint_frame(name)`: a
        /// joint of a part of a use in depth, checked and handed to the frame's `read`; and `world(name)`, where a thing
        /// stands in the world.
        mutating func readJoint(_ f: String, _ args: [Expression], at offset: Int) throws -> Value {
            let two = f == "joint_seen"
            guard let first = args.first, case .quoted(let name) = first.kind, !name.isEmpty, args.count == 1 || (two && args.count == 2) else {
                throw Failure(offset: offset, expected: two
                    ? "`joint_seen(name)` takes a part's name in quotes, and perhaps a point in depth of its space, as `joint_seen('foot', [0, -10, 12])`"
                    : f == "world" ? "`world(name)` takes a thing's name in quotes, as `world('walker')`"
                    : "`\(f)(name)` takes a part's name in quotes, as `\(f)('foot')`")
            }
            guard let now = now else { throw Failure(offset: offset, expected: Bingo.readInEachFrame("`\(f)(…)`")) }
            var local: [Double]?
            if args.count == 2 {
                guard case .point3(let x, let y, let z) = try value(args[1]) else {
                    throw Failure(offset: args[1].offset, expected: "a point in depth of the part's space, `[x, y, z]`, for `joint_seen`'s second value")
                }
                local = [x, y, z]
            }
            do {
                return try now.read(Read(what: f, name: name, copy: nil, offset: offset, local: local))
            } catch let failure as Failure {
                throw Failure(offset: offset, expected: failure.expected)
            } catch {
                throw Failure(offset: offset, expected: "\(error)")
            }
        }

        /// `route_at(d)` and `route_heading(d)`, or with a route's name in quotes first: the point in depth `d` px
        /// along the route, and its heading there in degrees about y, 0 toward +z, read off the scene.
        mutating func readRoute(_ f: String, _ args: [Expression], at offset: Int) throws -> Value {
            let named: String?
            if args.count == 2, case .quoted(let name) = args[0].kind { named = name } else { named = nil }
            guard args.count == 1 || named != nil else {
                throw Failure(offset: offset, expected: "`\(f)(d)` takes a distance along the route of the use its thing rides with, or a route's name in quotes and a distance, as `\(f)('path', travel)`")
            }
            guard let now = now else { throw Failure(offset: offset, expected: Bingo.readInEachFrame("`\(f)(…)`")) }
            let d = try number(args[args.count - 1], "the distance along the route `\(f)` reads")
            guard d.isFinite else { throw Failure(offset: args[args.count - 1].offset, expected: "a distance that is a number, not \(CastMembers.written(d))") }
            do {
                return try now.read(Read(what: f, name: named ?? "", copy: nil, offset: offset, share: d))
            } catch let failure as Failure {
                throw Failure(offset: offset, expected: failure.expected)
            } catch {
                throw Failure(offset: offset, expected: "\(error)")
            }
        }

        /// An outline reader's call, `along('track', f)`, `heading('track', f, k)` or `length('track')`, checked and
        /// handed to the frame's `read` with its share.
        mutating func readOutline(_ f: String, _ args: [Expression], at offset: Int) throws -> Value {
            let shape = f == "length" ? "`length(name)` takes a thing's name in quotes and at most a copy, as `length('track')`"
                : "`\(f)(name, f)` takes a thing's name in quotes, a share of its outline and at most a copy, as `\(f)('track', t / 4)`"
            let k = Bingo.outlineCopyIndex(f)
            guard let first = args.first, case .quoted(let name) = first.kind, args.count >= k, args.count <= k + 1 else {
                throw Failure(offset: offset, expected: shape)
            }
            guard let now = now else { throw Failure(offset: offset, expected: Bingo.readInEachFrame("`\(f)(…)`")) }
            var share: Double?
            if f != "length" {
                let s = try number(args[1], "the share of the outline `\(f)` reads")
                guard s.isFinite else { throw Failure(offset: args[1].offset, expected: "a share of the outline that is a number, not \(CastMembers.written(s))") }
                share = s
            }
            var copy: Int?
            if args.count == k + 1 {
                let c = try number(args[k], "the copy `\(f)` reads")
                guard c >= 0, c == c.rounded() else {
                    throw Failure(offset: args[k].offset, expected: "a copy that is a whole number from 0, not \(CastMembers.written(c))")
                }
                copy = Int(c)
            }
            do {
                return try now.read(Read(what: f, name: name, copy: copy, offset: offset, share: share))
            } catch let failure as Failure {
                throw Failure(offset: offset, expected: failure.expected)
            } catch {
                throw Failure(offset: offset, expected: "\(error)")
            }
        }
    }

    /// Whether `e` is written in the shape of a word: a quoted literal, a call to the built-in `join`, or an `if`
    /// with such a branch. Read without working anything out, for the `if` whose taken branch is not a word.
    static func givesWord(_ e: Expression, _ program: Program?) -> Bool {
        if Cores.stackLow() { return false }
        switch e.kind {
        case .quoted: return true
        case .reserved(let r): return r == .lightSky
        case .call(let callee, let args):
            let f = callee.name
            guard program?.functions[f] == nil else { return false }
            if f == "join" || f == "format" || f == "shade" { return true }
            return f == "mix" && args.count == 3 && (givesWord(args[0], program) || givesWord(args[1], program))
        case .choose(_, let a, let b): return givesWord(a, program) || givesWord(b, program)
        default: return false
        }
    }

    /// Whether `e` is written in the shape of a number or a point, so it cannot give a word: a number, a point,
    /// arithmetic, a negation, a comparison, a `sum`, a reader or a built-in that gives a number, or an `if` with such
    /// a branch. Read without working anything out, for the `if` whose taken branch is a word. It errs one way only:
    /// `mix`, `item`, `column`, a name and a file's own `fn` may give either kind, and are never judged a number.
    static func givesNumber(_ e: Expression, _ program: Program?) -> Bool {
        if Cores.stackLow() { return false }
        switch e.kind {
        case .number, .negate, .point, .list, .chain, .compare, .total, .gather: return true
        case .index: return false
        case .moment(_, _, let body): return givesNumber(body, program)
        case .call(let callee, _):
            let f = callee.name
            if program?.functions[f] != nil { return false }
            if readers.contains(f) || outlineReaders.contains(f) || pairReaders.contains(f) { return true }
            if ["vel", "world_vel", "count", "total", "most", "least", "ease", "shot_length", "material", "jaunt", "hang", "trip_time", "squash", "stretch", "accel", "carry", "rolled", "impact"].contains(f) { return true }
            if ["join", "format", "mix", "shade", "item", "column"].contains(f) { return false }
            return functions[f] != nil
        case .choose(_, let a, let b): return givesNumber(a, program) || givesNumber(b, program)
        case .name, .local, .reserved, .quoted: return false
        }
    }

    /// An arithmetic operator, read when a formula is parsed.
    enum Arith {
        case add, subtract, multiply, divide

        /// It as written.
        var text: String {
            switch self {
            case .add: "+"
            case .subtract: "-"
            case .multiply: "*"
            case .divide: "/"
            }
        }
    }

    /// A comparison, read when a formula is parsed.
    enum Comparison: CaseIterable {
        case less, lessOrEqual, greater, greaterOrEqual, equal, notEqual

        /// It as written.
        var text: String {
            switch self {
            case .less: "<"
            case .lessOrEqual: "<="
            case .greater: ">"
            case .greaterOrEqual: ">="
            case .equal: "=="
            case .notEqual: "!="
            }
        }

        /// Whether it holds of two numbers.
        func holds(_ l: Double, _ r: Double) -> Bool {
            switch self {
            case .less: l < r
            case .lessOrEqual: l <= r
            case .greater: l > r
            case .greaterOrEqual: l >= r
            case .equal: l == r
            case .notEqual: l != r
            }
        }
    }

    static func arithmetic(_ op: Arith, _ a: Value, _ b: Value, at offset: Int) throws -> Value {
        // Two numbers, nearly all arithmetic, first.
        if case .number(let x) = a, case .number(let y) = b {
            switch op {
            case .add: return .number(x + y)
            case .subtract: return .number(x - y)
            case .multiply: return .number(x * y)
            case .divide: return .number(x / y)
            }
        }
        switch (op, a, b) {
        case (_, .list, _), (_, _, .list): throw Failure(offset: offset, expected: listTaken)
        case (.add, .point(let x, let y), .point(let u, let v)): return .point(x + u, y + v)
        case (.subtract, .point(let x, let y), .point(let u, let v)): return .point(x - u, y - v)
        case (.multiply, .point(let x, let y), .number(let k)), (.multiply, .number(let k), .point(let x, let y)): return .point(x * k, y * k)
        case (.divide, .point(let x, let y), .number(let k)): return .point(x / k, y / k)
        case (.add, .point3(let x, let y, let z), .point3(let u, let v, let w)): return .point3(x + u, y + v, z + w)
        case (.subtract, .point3(let x, let y, let z), .point3(let u, let v, let w)): return .point3(x - u, y - v, z - w)
        case (.multiply, .point3(let x, let y, let z), .number(let k)), (.multiply, .number(let k), .point3(let x, let y, let z)): return .point3(x * k, y * k, z * k)
        case (.divide, .point3(let x, let y, let z), .number(let k)): return .point3(x / k, y / k, z / k)
        // A turn or a transform composes with one of its own kind by `*`, `x * y` doing `y` first, as `Transform3` does.
        case (.multiply, .turn(let x), .turn(let y)): return .turn(x * y)
        case (.multiply, .transform(let x), .transform(let y)): return .transform(x * y)
        case (_, .turn, _), (_, _, .turn), (_, .transform, _), (_, _, .transform):
            let kind = { (v: Value) -> Bool in if case .turn = v { return true }; if case .transform = v { return true }; return false }
            let which = kind(a) ? a : b
            throw Failure(offset: offset, expected: "values that go together: \(which.kind) takes no arithmetic but `*` with another \(which.kind == "a turn" ? "turn" : "transform"), which composes the two, not \(a.kind) \(op.text) \(b.kind)")
        default:
            let verb: String
            switch op {
            case .add: verb = "added to"
            case .subtract: verb = "taken from"
            case .multiply: verb = "multiplied by"
            case .divide: verb = "divided by"
            }
            if op == .subtract { throw Failure(offset: offset, expected: "values of one kind: \(b.kind) cannot be \(verb) \(a.kind)") }
            throw Failure(offset: offset, expected: "values that go together: \(a.kind) cannot be \(verb) \(b.kind)")
        }
    }

    // MARK: - The functions

    /// A turn as Bingo writes one, `turning([x, y, z])` of its degrees, each number written by `number`.
    static func written(turn q: Turn3, number: (Double) -> String = CastMembers.written) -> String {
        // Each to a billionth of a degree, so a quarter read back from its quaternion is written 90.
        "turning([" + Scene.degrees(of: q).map { number((($0 * 1e9).rounded() / 1e9) + 0) }.joined(separator: ", ") + "])"
    }

    /// A transform as Bingo writes one: `transform([x, y, z], turning([a, b, c]))` where it is a move after a turn,
    /// with `scaled k` after it where it scales by `k` alike on every axis, and else its matrix's three rows.
    static func written(transform m: Transform3, number: (Double) -> String = CastMembers.written) -> String {
        let c = m.matrix.columns
        let axes = [SIMD3(c.0.x, c.0.y, c.0.z), SIMD3(c.1.x, c.1.y, c.1.z), SIMD3(c.2.x, c.2.y, c.2.z)]
        let k = simd_length(axes[0])
        let move = "[" + [c.3.x, c.3.y, c.3.z].map { number(abs($0) < 1e-9 ? 0 : $0) }.joined(separator: ", ") + "]"
        let alike = k > 1e-12 && axes.allSatisfy { abs(simd_length($0) - k) <= 1e-9 * max(1, k) }
            && abs(simd_dot(axes[0], axes[1])) <= 1e-9 * k * k && abs(simd_dot(axes[1], axes[2])) <= 1e-9 * k * k
            && abs(simd_dot(axes[0], axes[2])) <= 1e-9 * k * k && simd_dot(simd_cross(axes[0], axes[1]), axes[2]) > 0
        if alike {
            let turn = Turn3(simd_quatd(simd_double3x3(axes[0] / k, axes[1] / k, axes[2] / k)))
            let scaled = abs(k - 1) <= 1e-9 ? "" : " scaled \(number(k))"
            return "transform(\(move), \(written(turn: turn, number: number)))" + scaled
        }
        let rows = (0..<3).map { r in "[" + (0..<4).map { number(m.matrix[$0][r]) }.joined(separator: ", ") + "]" }
        return "transform rows [" + rows.joined(separator: ", ") + "]"
    }

    /// A turn or a transform as Bingo writes it, each number by `places`; any other value as `description`.
    static func written(_ v: Value, places: (Double) -> String) -> String {
        switch v {
        case .turn(let q): return written(turn: q, number: places)
        case .transform(let m): return written(transform: m, number: places)
        default: return v.description
        }
    }

    /// The refusal of arithmetic or a comparison with a list.
    static let listTaken = "a number or a point, not a list: a list is taken apart by place, as `v[0]`"

    /// Why a built-in refused its values, said after its signature.
    struct Refusal: Error {
        let text: String
    }

    /// A built-in function: how it is written, and what it does with its values in the scope of its call.
    struct Function {
        let signature: String
        /// One line on what it gives, for `liven bingo`.
        let gives: String
        let apply: ([Value], Scope) throws -> Value
    }

    /// The names Bingo has, which a `let`, a `fn` or a parameter may not take. A built-in function's name is not
    /// among them: a file's own `let` or `fn` of that name wins, so a function Liven adds later never stops a file
    /// that already chose its name.
    static var reserved: Set<String> { keywords.union(["i", "n", "pi", "frame_w", "frame_h", "t", "pose", "ago", "at_time", "light_from", "light_amount", "light_sky", "light_shine"]).union(readers).union(jointReaders) }

    /// The functions that read a list, which `Context.call` reads before any value is worked out.
    static let listFunctions: Set<String> = ["count", "item", "total", "most", "least", "column"]

    /// The refusal of a list read as a value: `what` is how it is written, `name` the name to show it read by.
    static func listRead(_ what: String, _ name: String?) -> String {
        "\(what) is a list: it is read by count, item, total, most, least or column, as `count(\(name ?? "team"))`"
    }

    private static func numbers(_ values: [Value], _ count: Int?, _ what: String) throws -> [Double] {
        if let count, values.count != count { throw Refusal(text: "takes \(what), not \(described(values))") }
        return try values.map {
            guard case .number(let d) = $0 else { throw Refusal(text: "takes \(what), not \(described(values))") }
            return d
        }
    }

    /// The points of a call that takes `count` of them and nothing else.
    private static func points(_ values: [Value], _ count: Int, _ what: String) throws -> [(x: Double, y: Double)] {
        guard values.count == count else { throw Refusal(text: "takes \(what), not \(described(values))") }
        return try values.map {
            guard case .point(let x, let y) = $0 else { throw Refusal(text: "takes \(what), not \(described(values))") }
            return (x, y)
        }
    }

    /// The parts of a point or a point in three dimensions, two or three of them.
    private static func parts(_ v: Value) -> [Double]? {
        switch v {
        case .point(let x, let y): return [x, y]
        case .point3(let x, let y, let z): return [x, y, z]
        default: return nil
        }
    }

    /// The parts of a call's one point, of either kind.
    private static func anyPoint(_ values: [Value]) throws -> [Double] {
        guard values.count == 1, let p = parts(values[0]) else {
            throw Refusal(text: "takes one point, not \(described(values))")
        }
        return p
    }

    /// The parts of a call's two points, both of one kind.
    private static func twoPoints(_ values: [Value]) throws -> ([Double], [Double]) {
        guard values.count == 2, let a = parts(values[0]), let b = parts(values[1]) else {
            throw Refusal(text: "takes two points, not \(described(values))")
        }
        guard a.count == b.count else { throw Refusal(text: "takes two values that go together: \(values[0].kind) cannot go with \(values[1].kind)") }
        return (a, b)
    }

    /// The point in three dimensions and the angle of a turn's call.
    private static func turning(_ values: [Value]) throws -> (x: Double, y: Double, z: Double, a: Double) {
        guard values.count == 2, case .point3(let x, let y, let z) = values[0], case .number(let a) = values[1] else {
            throw Refusal(text: "takes a point in three dimensions and an angle in degrees, not \(described(values))")
        }
        return (x, y, z, a)
    }

    /// A point's direction in degrees, 0 to the right and 90 down, so `polar(len(p), angle(p))` is `p`; exact at
    /// the quarter turns, and 0 for `[0, 0]`.
    static func direction(_ x: Double, _ y: Double) -> Double {
        if y == 0 { return x < 0 ? 180 : 0 }
        if x == 0 { return y > 0 ? 90 : -90 }
        return atan2(y, x) * 180 / Double.pi
    }

    /// The smoothstep cubic: 0 at `x <= lo`, 1 at `x >= hi`, `3f² − 2f³` between.
    static func smoothstep(_ lo: Double, _ hi: Double, _ x: Double) -> Double {
        guard lo != hi else { return x < lo ? 0 : 1 }
        let f = Swift.min(Swift.max((x - lo) / (hi - lo), 0), 1)
        return f * f * (3 - 2 * f)
    }

    private static func described(_ values: [Value]) -> String {
        values.isEmpty ? "nothing" : values.map(\.kind).joined(separator: ", ")
    }

    private static func each(_ name: String, _ scope: Scope) throws -> (i: Int, n: Int) {
        guard let each = scope.each else { throw Refusal(text: "reads `i` and `n`: it is for a value under `each`") }
        return each
    }

    /// An angle in degrees, as `tilt` and `spin` turn, its cosine and sine exact at every quarter turn.
    static func cosine(_ degrees: Double) -> Double { __cospi(degrees / 180) }
    static func sine(_ degrees: Double) -> Double { __sinpi(degrees / 180) }
    /// The inverse functions, in degrees, exact at the angles `sin` and `cos` are exact at.
    static func arcSine(_ x: Double) -> Double { x == 1 ? 90 : x == -1 ? -90 : x == 0 ? 0 : Foundation.asin(x) * 180 / Double.pi }
    static func arcCosine(_ x: Double) -> Double { x == 1 ? 0 : x == -1 ? 180 : x == 0 ? 90 : Foundation.acos(x) * 180 / Double.pi }
    static func arcTangent(_ x: Double) -> Double { x == 0 ? 0 : Foundation.atan(x) * 180 / Double.pi }
    static func arcTangent2(_ y: Double, _ x: Double) -> Double {
        if y == 0 { return x < 0 ? 180 : 0 }
        if x == 0 { return y > 0 ? 90 : -90 }
        return Foundation.atan2(y, x) * 180 / Double.pi
    }
    static func hypotenuse(_ n: [Double]) -> Double { n.count == 2 ? hypot(n[0], n[1]) : n.reduce(0) { $0 + $1 * $1 }.squareRoot() }

    // The numeric bodies of the built-ins the flat program calls natively (`Bingo.Compiled`): each is the one body,
    // called by its `functions` entry and by the flat program, so the two give the same bits.

    static func polarPoint(_ r: Double, _ angle: Double) -> (x: Double, y: Double) { (r * cosine(angle), r * sine(angle)) }
    static func turned(_ f: Double) -> Double { f * 360 }
    static func absolute(_ x: Double) -> Double { Swift.abs(x) }
    static func nearest(_ x: Double) -> Double { x.rounded() }
    static func below(_ x: Double) -> Double { x.rounded(.down) }
    static func above(_ x: Double) -> Double { x.rounded(.up) }
    static func fraction(_ x: Double) -> Double { x - x.rounded(.down) }
    static func root(_ x: Double) -> Double { x.squareRoot() }
    static func exponential(_ x: Double) -> Double { Foundation.exp(x) }
    static func signum(_ x: Double) -> Double { x > 0 ? 1 : x < 0 ? -1 : 0 }
    static func remapped(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double { c + (x - a) / (b - a) * (d - c) }
    static func pulsed(_ x: Double, _ start: Double, _ length: Double) -> Double { x >= start && x < start + length ? 1 : 0 }
    static func clamped(_ x: Double, _ lo: Double, _ hi: Double) -> Double { Swift.min(Swift.max(x, lo), hi) }
    /// The lesser of a running least and the next value, as a sequence's `min()` keeps its first least.
    static func least(_ sofar: Double, _ next: Double) -> Double { next < sofar ? next : sofar }
    /// The greater of a running greatest and the next value, as a sequence's `max()` keeps its last greatest.
    static func greatest(_ sofar: Double, _ next: Double) -> Double { sofar < next ? next : sofar }
    static func power(_ a: Double, _ b: Double) -> Double { Foundation.pow(a, b) }
    /// `gauss(d, s)`, written as a file's own `exp(0 - d * d / (2 * s * s))` works out, bit for bit.
    static func gaussian(_ d: Double, _ s: Double) -> Double { exponential(0 - d * d / (2 * s * s)) }
    /// `superellipse(a, w, d, e)`, written as a file's own
    /// `pow(pow(abs(sin(a)) / w, e) + pow(abs(cos(a)) / d, e), 0 - 1 / e)` works out, bit for bit.
    static func superellipse(_ a: Double, _ w: Double, _ d: Double, _ e: Double) -> Double {
        power(power(absolute(sine(a)) / w, e) + power(absolute(cosine(a)) / d, e), 0 - 1 / e)
    }
    /// `cross(a, b)`.
    static func cross3(_ ax: Double, _ ay: Double, _ az: Double, _ bx: Double, _ by: Double, _ bz: Double) -> (x: Double, y: Double, z: Double) {
        (ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx)
    }
    /// `a mod b` with the sign of `b`, for a `b` that is not 0.
    static func modulo(_ a: Double, _ b: Double) -> Double {
        var r = fmod(a, b)
        if r != 0, (r < 0) != (b < 0) { r += b }
        return r == 0 ? 0 : r
    }
    static func len2(_ x: Double, _ y: Double) -> Double { hypot(x, y) }
    static func len3(_ x: Double, _ y: Double, _ z: Double) -> Double { (x * x + y * y + z * z).squareRoot() }
    static func dist2(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Double { hypot(ax - bx, ay - by) }
    static func dist3(_ ax: Double, _ ay: Double, _ az: Double, _ bx: Double, _ by: Double, _ bz: Double) -> Double {
        (0 + (ax - bx) * (ax - bx) + (ay - by) * (ay - by) + (az - bz) * (az - bz)).squareRoot()
    }
    static func dot2(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Double { 0 + ax * bx + ay * by }
    static func dot3(_ ax: Double, _ ay: Double, _ az: Double, _ bx: Double, _ by: Double, _ bz: Double) -> Double { 0 + ax * bx + ay * by + az * bz }
    static func unit2(_ x: Double, _ y: Double) -> (x: Double, y: Double) {
        let l = (0 + x * x + y * y).squareRoot()
        return l == 0 ? (0, 0) : (x / l, y / l)
    }
    static func unit3(_ x: Double, _ y: Double, _ z: Double) -> (x: Double, y: Double, z: Double) {
        let l = (0 + x * x + y * y + z * z).squareRoot()
        return l == 0 ? (0, 0, 0) : (x / l, y / l, z / l)
    }
    static func rotatedX(_ x: Double, _ y: Double, _ z: Double, _ a: Double) -> (x: Double, y: Double, z: Double) {
        let c = cosine(a), s = sine(a)
        return (x, y * c - z * s, y * s + z * c)
    }
    static func rotatedY(_ x: Double, _ y: Double, _ z: Double, _ a: Double) -> (x: Double, y: Double, z: Double) {
        let c = cosine(a), s = sine(a)
        return (x * c + z * s, y, -x * s + z * c)
    }
    static func rotatedZ(_ x: Double, _ y: Double, _ z: Double, _ a: Double) -> (x: Double, y: Double, z: Double) {
        let c = cosine(a), s = sine(a)
        return (x * c - y * s, x * s + y * c, z)
    }
    /// A point in depth laid on the frame, its y turned over and, with a `lift`, a nearer point drawn farther from y = 0.
    static func projected(_ x: Double, _ y: Double, _ z: Double, lift: Double?) -> (x: Double, y: Double) {
        guard let lift else { return (x, -y) }
        return (x, -y * (1 + lift * z))
    }

    /// `a + (b − a)·f`, for two numbers, two points or two points in three dimensions.
    static func mix(_ a: Value, _ b: Value, _ f: Double) -> Value? {
        switch (a, b) {
        case (.number(let x), .number(let y)): return .number(x + (y - x) * f)
        case (.point(let x, let y), .point(let u, let v)): return .point(x + (u - x) * f, y + (v - y) * f)
        case (.point3(let x, let y, let z), .point3(let u, let v, let w)): return .point3(x + (u - x) * f, y + (v - y) * f, z + (w - z) * f)
        default: return nil
        }
    }

    /// The format names `format` takes, in the order a refusal lists them.
    static let formats = ["count", "percent", "whole", "fixed1", "fixed2"]

    /// `x` written in the format `name`, with a comma for thousands and a point for decimals whatever the Mac's
    /// region: `count` rounded with thousands (`1,204`), `percent` times 100 rounded with a `%`, `whole` rounded
    /// with no separator, `fixed1` and `fixed2` to one and two decimals. A negative number starts with `-`, and a
    /// number that rounds to zero has no sign.
    static func formatted(_ x: Double, _ name: String) -> String {
        let value = name == "percent" ? x * 100 : x
        let places = name == "fixed1" ? 1 : name == "fixed2" ? 2 : 0
        var scale = 1.0
        for _ in 0..<places { scale *= 10 }
        let r = (abs(value) * scale).rounded(.toNearestOrAwayFromZero)
        var digits: String
        if r < 9e15 {
            digits = String(Int64(r))
        } else {
            digits = String(format: "%.0f", r)
        }
        if places > 0 {
            while digits.count <= places { digits = "0" + digits }
            digits.insert(".", at: digits.index(digits.endIndex, offsetBy: -places))
        }
        if name == "count" {
            var grouped = ""
            for (k, c) in digits.reversed().enumerated() {
                if k > 0, k % 3 == 0 { grouped.append(",") }
                grouped.append(c)
            }
            digits = String(grouped.reversed())
        }
        let sign = value < 0 && r > 0 ? "-" : ""
        return sign + digits + (name == "percent" ? "%" : "")
    }

    /// A color word as a paint key reads it: a hex color, or a role of the scope's style, the underlay's under its own.
    static func color(_ word: String, _ scope: Scope) throws -> CGColor {
        if word.hasPrefix("#") {
            let digits = word.dropFirst()
            guard digits.count == 6 || digits.count == 8, digits.allSatisfy(\.isHexDigit) else {
                throw Refusal(text: "takes two colors and a number, and `\(word)` is no hex color: write it `#rrggbb` or `#rrggbbaa`")
            }
            return rgb(word)
        }
        guard let style = scope.style else {
            throw Refusal(text: "reads the color `\(word)` in a movie's style, and there is none here: give a movie, or write the color in hex, as `#e05a3a`")
        }
        guard style.has(word) else {
            let roles = style.palette.keys.sorted().joined(separator: ", ")
            throw Refusal(text: "takes two colors and a number, and `\(word)` is neither a color of style `\(style.name)` nor a hex color (it has: \(roles))")
        }
        do {
            return rgb(try style.hex(word))
        } catch let e as LivenError {
            throw Refusal(text: "takes two colors and a number: \(e.description)")
        }
    }

    /// A color written as a word: `#rrggbb`, or `#rrggbbaa` when it is not opaque.
    static func hexWord(_ c: CGColor) -> String {
        let k = Ink.components(c).map { Int((Swift.min(Swift.max($0, 0), 1) * 255).rounded()) }
        let rgb = String(format: "#%02x%02x%02x", k[0], k[1], k[2])
        return k[3] == 255 ? rgb : rgb + String(format: "%02x", k[3])
    }

    /// The SplitMix64 finalizer [P11].
    static func splitmix64(_ x: UInt64) -> UInt64 {
        var z = x &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// `rand(seed, …)`: an integer hash of the arguments' bits, the same on every machine and every run, in `[0, 1)`.
    static func rand(_ seeds: [Double]) -> Double {
        var h: UInt64 = 0x9E37_79B9_7F4A_7C15
        for s in seeds { h = splitmix64(h ^ (s == 0 ? 0 : s).bitPattern) }
        return Double(h >> 11) / 9_007_199_254_740_992
    }

    /// `noise(x, seed)`: value noise over whole numbers. Each whole number's value is `rand(seed, k)` taken to
    /// -1…1, and between two whole numbers the value is eased from one to the next by the smoothstep cubic, so it
    /// changes smoothly with `x`, stays from -1 to 1, and is the same for the same arguments on every run.
    static func noise(_ x: Double, seed: Double = 0) -> Double {
        let k = x.rounded(.down)
        let a = rand([seed, k]) * 2 - 1
        let b = rand([seed, k + 1]) * 2 - 1
        return a + (b - a) * smoothstep(0, 1, x - k)
    }

    /// The functions every expression may call, Table T02.
    static let functions: [String: Function] = {
        func one(_ name: String, _ gives: String, _ f: @escaping (Double) throws -> Double) -> (String, Function) {
            (name, Function(signature: "\(name)(x)", gives: gives) { v, _ in .number(try f(try numbers(v, 1, "one number")[0])) })
        }
        let list: [(String, Function)] = [
            ("polar", Function(signature: "polar(r, angle)", gives: "the point `[r·cos angle, r·sin angle]`; angle in degrees, 90 points down") { v, _ in
                let n = try numbers(v, 2, "two numbers")
                let p = polarPoint(n[0], n[1]); return .point(p.x, p.y)
            }),
            ("turn", Function(signature: "turn(f)", gives: "the angle of a fraction of a turn, `f × 360`") { v, _ in
                .number(turned(try numbers(v, 1, "one number")[0]))
            }),
            ("spread", Function(signature: "spread(a, b)", gives: "runs from `a` to `b` over the `n` copies of an `each`; numbers or points") { v, scope in
                let (i, n) = try each("spread", scope)
                guard v.count == 2, let first = mix(v[0], v[1], 0) else { throw Refusal(text: "takes two numbers or two points, not \(described(v))") }
                guard n > 1 else { return first }
                return mix(v[0], v[1], Double(i) / Double(n - 1))!
            }),
            ("stagger", Function(signature: "stagger(gap)", gives: "`i × gap` over the copies of an `each`: 0 for the first, then a `gap` more for each; a number or a point") { v, scope in
                let (i, _) = try each("stagger", scope)
                guard v.count == 1 else { throw Refusal(text: "takes one number or one point, not \(described(v))") }
                switch v[0] {
                case .number(let g): return .number(Double(i) * g)
                case .point(let x, let y): return .point(Double(i) * x, Double(i) * y)
                case .point3(let x, let y, let z): return .point3(Double(i) * x, Double(i) * y, Double(i) * z)
                case .word, .list, .turn, .transform: throw Refusal(text: "takes one number or one point, not \(described(v))")
                }
            }),
            ("grid", Function(signature: "grid(cols, gap)", gives: "the `i`th cell's point, `cols` to a row, `gap` a number or a point") { v, scope in
                let (i, _) = try each("grid", scope)
                guard v.count == 2, case .number(let cols) = v[0] else { throw Refusal(text: "takes a whole number and a number or a point, not \(described(v))") }
                guard cols >= 1, cols == cols.rounded() else { throw Refusal(text: "takes a whole number of columns from 1 up, not \(CastMembers.written(cols))") }
                let (gx, gy): (Double, Double)
                switch v[1] {
                case .number(let g): (gx, gy) = (g, g)
                case .point(let x, let y): (gx, gy) = (x, y)
                case .word, .point3, .list, .turn, .transform: throw Refusal(text: "takes a whole number and a number or a point, not \(described(v))")
                }
                let c = Int(cols)
                return .point(Double(i % c) * gx, Double(i / c) * gy)
            }),
            ("rand", Function(signature: "rand(seed, …)", gives: "a number from 0 up to 1, the same for the same seeds every time") { v, _ in
                guard !v.isEmpty else { throw Refusal(text: "takes one or more numbers, not nothing") }
                return .number(rand(try numbers(v, nil, "one or more numbers")))
            }),
            ("noise", Function(signature: "noise(x, seed)", gives: "a number from -1 to 1 that changes smoothly with `x`, the same for the same arguments every time; `seed` may be left out") { v, _ in
                guard v.count == 1 || v.count == 2 else { throw Refusal(text: "takes one or two numbers, not \(described(v))") }
                let n = try numbers(v, nil, "one or two numbers")
                return .number(noise(n[0], seed: n.count == 2 ? n[1] : 0))
            }),
            // `ease` takes a curve's name in quotes, which is not a value, so `Context.call` reads it before any value
            // is worked out (`Context.ease`); its row is here for the listing and the names a refusal offers.
            ("ease", Function(signature: "ease('name', f)", gives: "a named curve's value at `f`, held from 0 to 1; the names `liven curves` lists") { _, _ in
                throw Refusal(text: "takes a curve's name in quotes and a number")
            }),
            // `format` takes a format's name in quotes, read as `ease`'s is (`Context.format`).
            ("format", Function(signature: "format(x, 'name')", gives: "the number `x` as a word: `count` (1,204), `percent` (times 100, with %), `whole` (rounded), `fixed1` and `fixed2` (one and two decimals)") { _, _ in
                throw Refusal(text: "takes a number and a format's name in quotes")
            }),
            // `shot_length` takes a shot's name in quotes, read as `ease`'s is (`Context.shotLength`).
            ("shot_length", Function(signature: "shot_length('name')", gives: "the length in seconds of the movie's shot `name`; inside a shot, `cut` is its own") { _, _ in
                throw Refusal(text: "takes a shot's name in quotes")
            }),
            // `material` takes a thing's name and a key in quotes, read off the scene (`Context.material`).
            ("material", Function(signature: "material('name', 'key')", gives: "the number `key` of the thing `name`'s material: bounce, friction, give, ring or weight, its own written bounce, friction or mass first; `material('key')` reads the thing it is on") { _, _ in
                throw Refusal(text: "takes a thing's name and a key in quotes")
            }),
            // `jaunt` takes a thing's name in quotes, or nothing, read off the scene (`Context.jaunt`).
            ("jaunt", Function(signature: "jaunt('name')", gives: "how far past true the thing `name` moves, 0 to 2, its own `jaunt` else its group's, the movie's or its style's; `jaunt()` reads the thing it is on") { _, _ in
                throw Refusal(text: "takes a thing's name in quotes, or nothing")
            }),
            // `trip_time` reads the jaunt and the material of the thing it is on (`Context.tripTime`).
            ("trip_time", Function(signature: "trip_time(dur, distance)", gives: "the seconds a trip of `distance` px takes the thing it is on: `dur` for 600 px, longer for a farther trip and a heavier material, held between half and twice `dur` and laid toward `dur` as its `jaunt` falls below 1") { _, _ in
                throw Refusal(text: "reads the thing it is on")
            }),
            // `hang` takes a thing's name in quotes, or nothing, read off the scene (`Context.hang`).
            ("hang", Function(signature: "hang('name')", gives: "which way the thing `name` hangs from its pivot at rest, a point in px from its pivot to the middle of its box in its group's space: down for an arm, up for a head; `hang()` reads the thing it is on") { _, _ in
                throw Refusal(text: "takes a thing's name in quotes, or nothing")
            }),
            // The list functions take a list, which is not a value, so `Context.call` reads them before any value
            // is worked out (`Context.listCall`); their rows are here for the listing and the names a refusal offers.
            ("count", Function(signature: "count(list)", gives: "the number of items or rows of a list") { _, _ in throw Refusal(text: "takes a list's name") }),
            ("item", Function(signature: "item(list, k)", gives: "the kth item of a list of numbers or points, from 0") { _, _ in throw Refusal(text: "takes a list's name and a number") }),
            ("total", Function(signature: "total(list)", gives: "the sum of a list of numbers; 0 for an empty list") { _, _ in throw Refusal(text: "takes a list's name") }),
            ("most", Function(signature: "most(list)", gives: "the greatest of a list of numbers") { _, _ in throw Refusal(text: "takes a list's name") }),
            ("least", Function(signature: "least(list)", gives: "the least of a list of numbers") { _, _ in throw Refusal(text: "takes a list's name") }),
            ("column", Function(signature: "column(rows, 'field')", gives: "the list of one field of every row, for the other list functions") { _, _ in throw Refusal(text: "takes rows and a field's name in quotes") }),
            one("sin", "the sine of an angle in degrees") { sine($0) },
            one("cos", "the cosine of an angle in degrees") { cosine($0) },
            one("tan", "the tangent of an angle in degrees") { __tanpi($0 / 180) },
            one("abs", "the number without its sign") { absolute($0) },
            one("round", "the nearest whole number, halves away from zero") { nearest($0) },
            one("floor", "the whole number at or below") { below($0) },
            one("ceil", "the whole number at or above") { above($0) },
            one("fract", "the part of a number past the whole number at or below it, `x − floor(x)`, from 0 up to 1") { fraction($0) },
            ("remap", Function(signature: "remap(x, a, b, c, d)", gives: "`x` carried from the range `a…b` to `c…d`, not held to it") { v, _ in
                let n = try numbers(v, 5, "five numbers")
                guard n[1] != n[2] else { throw Refusal(text: "takes a range `a…b` with two ends, not one: `a` and `b` are both \(CastMembers.written(n[1]))") }
                return .number(remapped(n[0], n[1], n[2], n[3], n[4]))
            }),
            ("pulse", Function(signature: "pulse(x, start, length)", gives: "1 from `start` up to but not at `start + length`, 0 elsewhere") { v, _ in
                let n = try numbers(v, 3, "three numbers")
                guard n[2] >= 0 else { throw Refusal(text: "takes a length from 0 up, not \(CastMembers.written(n[2]))") }
                return .number(pulsed(n[0], n[1], n[2]))
            }),
            one("sqrt", "the square root of a number from 0 up") { x in
                guard x >= 0 else { throw Refusal(text: "takes a number from 0 up, not \(CastMembers.written(x))") }
                return root(x)
            },
            one("exp", "e to the power of a number") { exponential($0) },
            one("sign", "-1, 0 or 1, as the number is below, at or above 0") { signum($0) },
            one("asin", "the angle in degrees, -90 to 90, whose sine is a number from -1 to 1") { x in
                guard (-1...1).contains(x) else { throw Refusal(text: "takes a number from -1 to 1, not \(CastMembers.written(x))") }
                return arcSine(x)
            },
            one("acos", "the angle in degrees, 0 to 180, whose cosine is a number from -1 to 1") { x in
                guard (-1...1).contains(x) else { throw Refusal(text: "takes a number from -1 to 1, not \(CastMembers.written(x))") }
                return arcCosine(x)
            },
            one("atan", "the angle in degrees, -90 to 90, whose tangent is a number") { arcTangent($0) },
            ("atan2", Function(signature: "atan2(y, x)", gives: "the angle in degrees, -180 to 180, from [0, 0] to [x, y]: 0 to the right and 90 down; `angle([x, y])` but for its range") { v, _ in
                let n = try numbers(v, 2, "two numbers, y and x")
                return .number(arcTangent2(n[0], n[1]))
            }),
            ("hypot", Function(signature: "hypot(a, b, …)", gives: "the square root of the sum of the squares of two or more numbers") { v, _ in
                guard v.count >= 2 else { throw Refusal(text: "takes two or more numbers, not \(described(v))") }
                return .number(hypotenuse(try numbers(v, nil, "two or more numbers")))
            }),
            one("sinh", "the hyperbolic sine of a number") { Foundation.sinh($0) },
            one("cosh", "the hyperbolic cosine of a number") { Foundation.cosh($0) },
            one("tanh", "the hyperbolic tangent of a number, from -1 to 1") { Foundation.tanh($0) },
            one("asinh", "the number whose hyperbolic sine is a number") { Foundation.asinh($0) },
            one("acosh", "the number from 0 up whose hyperbolic cosine is a number from 1 up") { x in
                guard x >= 1 else { throw Refusal(text: "takes a number from 1 up, not \(CastMembers.written(x))") }
                return Foundation.acosh(x)
            },
            one("atanh", "the number whose hyperbolic tangent is a number between -1 and 1") { x in
                guard x > -1, x < 1 else { throw Refusal(text: "takes a number between -1 and 1, not \(CastMembers.written(x))") }
                return Foundation.atanh(x)
            },
            one("log", "the natural logarithm of a number above 0, the power e is raised to to give it") { x in
                guard x > 0 else { throw Refusal(text: "takes a number above 0, not \(CastMembers.written(x))") }
                return Foundation.log(x)
            },
            one("log2", "the base-2 logarithm of a number above 0") { x in
                guard x > 0 else { throw Refusal(text: "takes a number above 0, not \(CastMembers.written(x))") }
                return Foundation.log2(x)
            },
            one("log10", "the base-10 logarithm of a number above 0") { x in
                guard x > 0 else { throw Refusal(text: "takes a number above 0, not \(CastMembers.written(x))") }
                return Foundation.log10(x)
            },
            one("exp2", "2 to the power of a number") { Foundation.exp2($0) },
            one("cbrt", "the cube root of a number, negative for a negative number") { Foundation.cbrt($0) },
            one("trunc", "the whole number toward 0") { $0.rounded(.towardZero) },
            one("deg", "an angle in radians in degrees, `r × 180 / pi`") { $0 * 180 / Double.pi },
            one("rad", "an angle in degrees in radians, `d × pi / 180`") { $0 * Double.pi / 180 },
            ("step", Function(signature: "step(edge, x)", gives: "0 below `edge`, 1 at or above it") { v, _ in
                let n = try numbers(v, 2, "two numbers")
                return .number(n[1] < n[0] ? 0 : 1)
            }),
            ("wrap", Function(signature: "wrap(x, lo, hi)", gives: "`x` wrapped into `lo` up to but not at `hi`, as an angle wraps into 0 up to 360") { v, _ in
                let n = try numbers(v, 3, "three numbers")
                guard n[1] != n[2] else { throw Refusal(text: "takes a range `lo…hi` with two ends, not one: both are \(CastMembers.written(n[1]))") }
                return .number(n[1] + modulo(n[0] - n[1], n[2] - n[1]))
            }),
            ("x", Function(signature: "x(p)", gives: "a point's x, in two dimensions or three") { v, _ in .number(try anyPoint(v)[0]) }),
            ("y", Function(signature: "y(p)", gives: "a point's y, in two dimensions or three") { v, _ in .number(try anyPoint(v)[1]) }),
            ("z", Function(signature: "z(p)", gives: "a point in three dimensions' z, larger nearer the viewer") { v, _ in
                guard v.count == 1, case .point3(_, _, let z) = v[0] else { throw Refusal(text: "takes one point in three dimensions, not \(described(v))") }
                return .number(z)
            }),
            ("rotx", Function(signature: "rotx(p, a)", gives: "a point in three dimensions turned `a` degrees about x, counter-clockwise seen from x's tip: its top tipped toward the viewer") { v, _ in
                let p = try turning(v)
                let r = rotatedX(p.x, p.y, p.z, p.a); return .point3(r.x, r.y, r.z)
            }),
            ("roty", Function(signature: "roty(p, a)", gives: "a point in three dimensions turned `a` degrees about y, counter-clockwise seen from above: a point in front going to the frame's right") { v, _ in
                let p = try turning(v)
                let r = rotatedY(p.x, p.y, p.z, p.a); return .point3(r.x, r.y, r.z)
            }),
            ("rotz", Function(signature: "rotz(p, a)", gives: "a point in three dimensions turned `a` degrees about z, counter-clockwise in the frame, against `tilt`") { v, _ in
                let p = try turning(v)
                let r = rotatedZ(p.x, p.y, p.z, p.a); return .point3(r.x, r.y, r.z)
            }),
            ("project", Function(signature: "project(p, lift)", gives: "a point in three dimensions laid on the frame, where y runs down, as `[x, −y]`; a `lift` draws a nearer point farther from y = 0, `[x, −y·(1 + lift·z)]`") { v, _ in
                guard (v.count == 1 || v.count == 2), case .point3(let x, let y, let z) = v[0] else {
                    throw Refusal(text: "takes a point in three dimensions and perhaps a lift, not \(described(v))")
                }
                guard v.count == 2 else { let p = projected(x, y, z, lift: nil); return .point(p.x, p.y) }
                guard case .number(let lift) = v[1] else { throw Refusal(text: "takes a number for its lift, not \(v[1].kind)") }
                let p = projected(x, y, z, lift: lift); return .point(p.x, p.y)
            }),
            ("turning", Function(signature: "turning(p)", gives: "a turn of `p`'s degrees about x, then y, then z, as a part's `turn` reads them; `turning(axis, a)`, `a` degrees about the point in depth `axis`") { v, _ in
                if v.count == 1, case .point3(let x, let y, let z) = v[0] { return .turn(Scene.turn(degrees: [x, y, z])) }
                guard v.count == 2, case .point3(let x, let y, let z) = v[0], case .number(let a) = v[1] else {
                    throw Refusal(text: "takes a point in depth of degrees, or an axis in depth and a number of degrees, not \(described(v))")
                }
                guard let axis = Direction3(x, y, z).unit else { throw Refusal(text: "takes an axis that is not `[0, 0, 0]`") }
                return .turn(Turn3(about: axis, by: a * .pi / 180))
            }),
            ("turned", Function(signature: "turned(r, p)", gives: "the point in depth `p` turned by the turn `r`, or the turn `p` turned by `r` after it, `r * p`") { v, _ in
                guard v.count == 2, case .turn(let r) = v[0] else { throw Refusal(text: "takes a turn and a point in depth or a turn, not \(described(v))") }
                switch v[1] {
                case .point3(let x, let y, let z): let p = r.turned(Point3(x, y, z)); return .point3(p.x, p.y, p.z)
                case .turn(let q): return .turn(r * q)
                default: throw Refusal(text: "takes a turn and a point in depth or a turn, not \(described(v))")
                }
            }),
            ("transform", Function(signature: "transform(at, r)", gives: "a transform that turns by the turn `r` and then moves to the point in depth `at`") { v, _ in
                guard v.count == 2, case .point3(let x, let y, let z) = v[0], case .turn(let r) = v[1] else {
                    throw Refusal(text: "takes a point in depth and a turn, not \(described(v))")
                }
                return .transform(Transform3(turn: r, move: Direction3(x, y, z)))
            }),
            ("moved", Function(signature: "moved(m, p)", gives: "the point in depth `p` carried by the transform `m`") { v, _ in
                guard v.count == 2, case .transform(let m) = v[0], case .point3(let x, let y, let z) = v[1] else {
                    throw Refusal(text: "takes a transform and a point in depth, not \(described(v))")
                }
                let p = m.moved(Point3(x, y, z)); return .point3(p.x, p.y, p.z)
            }),
            ("inverse", Function(signature: "inverse(x)", gives: "the turn or the transform that undoes `x`: `x * inverse(x)` does nothing") { v, _ in
                guard v.count == 1 else { throw Refusal(text: "takes one turn or one transform, not \(described(v))") }
                switch v[0] {
                case .turn(let r): return .turn(r.inverse)
                case .transform(let m):
                    guard let i = m.inverse else { throw Refusal(text: "takes a transform that can be undone, not one that flattens") }
                    return .transform(i)
                default: throw Refusal(text: "takes one turn or one transform, not \(described(v))")
                }
            }),
            ("angle", Function(signature: "angle(p)", gives: "a point's direction in degrees, 0 to the right and 90 down; `polar(len(p), angle(p))` is `p`") { v, _ in
                let p = try points(v, 1, "one point")[0]
                return .number(direction(p.x, p.y))
            }),
            ("unit", Function(signature: "unit(p)", gives: "the point of length 1 in a point's direction, `[0, 0]` for `[0, 0]`") { v, _ in
                let p = try anyPoint(v)
                if p.count == 2 { let u = unit2(p[0], p[1]); return .point(u.x, u.y) }
                let u = unit3(p[0], p[1], p[2]); return .point3(u.x, u.y, u.z)
            }),
            ("dot", Function(signature: "dot(a, b)", gives: "two points' dot product, `ax·bx + ay·by` (`+ az·bz` in three dimensions)") { v, _ in
                let (a, b) = try twoPoints(v)
                return .number(a.count == 2 ? dot2(a[0], a[1], b[0], b[1]) : dot3(a[0], a[1], a[2], b[0], b[1], b[2]))
            }),
            ("cross", Function(signature: "cross(a, b)", gives: "two points in depth's cross product, the point in depth square to both, by the right hand") { v, _ in
                guard v.count == 2, case .point3(let ax, let ay, let az) = v[0], case .point3(let bx, let by, let bz) = v[1] else {
                    throw Refusal(text: "takes two points in depth, not \(described(v))")
                }
                let c = cross3(ax, ay, az, bx, by, bz)
                return .point3(c.x, c.y, c.z)
            }),
            ("gauss", Function(signature: "gauss(d, s)", gives: "a bell: 1 at `d` 0, falling away with the distance `d` at the spread `s`, `exp(−d² / 2s²)`") { v, _ in
                let n = try numbers(v, 2, "a distance and a spread")
                guard n[1] != 0 else { throw Refusal(text: "takes a spread that is not 0") }
                return .number(gaussian(n[0], n[1]))
            }),
            ("superellipse", Function(signature: "superellipse(a, w, d, e)", gives: "the radius at `a` degrees of a rounded box `w` to the side (at 90) and `d` deep (at 0): an ellipse at `e` 2, squarer above it") { v, _ in
                let n = try numbers(v, 4, "an angle, two half-widths and an exponent")
                guard n[1] > 0, n[2] > 0, n[3] > 0 else { throw Refusal(text: "takes half-widths and an exponent above 0, not \(described(v))") }
                return .number(superellipse(n[0], n[1], n[2], n[3]))
            }),
            ("facing", Function(signature: "facing(n)", gives: "how squarely a face whose normal is `n` is turned to the light: `dot(unit(n), light_from)`, from -1 to 1; `n` is a point in depth, or a point of the frame, whose y runs down, read as `[x, −y, 0]`") { v, scope in
                guard v.count == 1 else { throw Refusal(text: "takes one point, a face's normal, not \(described(v))") }
                let n: [Double]
                switch v[0] {
                case .point(let x, let y): n = [x, -y, 0]
                case .point3(let x, let y, let z): n = [x, y, z]
                default: throw Refusal(text: "takes one point, a face's normal, not \(v[0].kind)")
                }
                let l = n.reduce(0) { $0 + $1 * $1 }.squareRoot()
                guard l > 0 else { throw Refusal(text: "takes a face's normal, which points some way, so not `[0, 0]`") }
                let f = scope.lightRead.from
                return .number((n[0] * f.x + n[1] * f.y + n[2] * f.z) / l)
            }),
            ("dist", Function(signature: "dist(a, b)", gives: "the distance between two points, `len(a - b)`") { v, _ in
                let (a, b) = try twoPoints(v)
                return .number(a.count == 2 ? dist2(a[0], a[1], b[0], b[1]) : dist3(a[0], a[1], a[2], b[0], b[1], b[2]))
            }),
            ("smooth", Function(signature: "smooth(lo, hi, x)", gives: "0 below `lo`, 1 above `hi`, eased between") { v, _ in
                let n = try numbers(v, 3, "three numbers")
                return .number(smoothstep(n[0], n[1], n[2]))
            }),
            ("mod", Function(signature: "mod(a, b)", gives: "the remainder of `a / b`, with the sign of `b`") { v, _ in
                let n = try numbers(v, 2, "two numbers")
                guard n[1] != 0 else { throw Refusal(text: "takes a `b` that is not 0") }
                return .number(modulo(n[0], n[1]))
            }),
            ("pow", Function(signature: "pow(a, b)", gives: "`a` to the power `b`") { v, _ in
                let n = try numbers(v, 2, "two numbers")
                return .number(power(n[0], n[1]))
            }),
            ("len", Function(signature: "len(p)", gives: "a point's length, its distance from [0, 0]") { v, _ in
                let p = try anyPoint(v)
                return .number(p.count == 2 ? len2(p[0], p[1]) : len3(p[0], p[1], p[2]))
            }),
            ("min", Function(signature: "min(a, b, …)", gives: "the least of two or more numbers") { v, _ in
                guard v.count >= 2 else { throw Refusal(text: "takes two or more numbers, not \(described(v))") }
                let n = try numbers(v, nil, "two or more numbers"); return .number(n.dropFirst().reduce(n[0], least))
            }),
            ("max", Function(signature: "max(a, b, …)", gives: "the greatest of two or more numbers") { v, _ in
                guard v.count >= 2 else { throw Refusal(text: "takes two or more numbers, not \(described(v))") }
                let n = try numbers(v, nil, "two or more numbers"); return .number(n.dropFirst().reduce(n[0], greatest))
            }),
            ("mix", Function(signature: "mix(a, b, f)", gives: "`a + (b − a)·f`, for two numbers or two points; for two colors, a role or hex each, the color `f` of the way from `a` to `b`, as a word in hex") { v, scope in
                if v.count == 3, case .number(let f) = v[2] {
                    switch (v[0], v[1]) {
                    case (.word(let a), .word(let b)):
                        let from = try color(a, scope), to = try color(b, scope)
                        return .word(hexWord(Ink.mix(from, to, f)))
                    case (.word, _), (_, .word):
                        let other = v[0].kind == "a word" ? v[1] : v[0]
                        throw Refusal(text: "takes two values that go together and a number: a word cannot be mixed with \(other.kind)")
                    default: break
                    }
                }
                guard v.count == 3, case .number(let f) = v[2], let m = mix(v[0], v[1], f) else {
                    if v.count == 3, case .number = v[2], parts(v[0]) != nil, parts(v[1]) != nil {
                        throw Refusal(text: "takes two values that go together and a number: \(v[0].kind) cannot be mixed with \(v[1].kind)")
                    }
                    throw Refusal(text: "takes two numbers or two points and a number, not \(described(v))")
                }
                return m
            }),
            ("shade", Function(signature: "shade(c, depth)", gives: "the color `c`, a role or hex, `depth` tones deep (1 when left out, 0 to 11) times the light's amount, as a word in hex: a role's named shade at 1") { v, scope in
                guard (1...2).contains(v.count), case .word(let c) = v[0] else {
                    throw Refusal(text: "takes a color, a role or hex, and a depth from 0 to 11, not \(described(v))")
                }
                var depth = 1.0
                if v.count == 2 {
                    guard case .number(let d) = v[1] else {
                        throw Refusal(text: "takes a color and a depth from 0 to 11, and its depth is \(v[1].kind)")
                    }
                    depth = d
                }
                guard depth.isFinite, (0...Shade.deepest).contains(depth) else {
                    throw Refusal(text: "takes a depth from 0 to 11 tones, not \(Value.number(depth).text)")
                }
                let style: Style
                if c.hasPrefix("#") {
                    guard Shade.parse(c) != nil, c.dropFirst().allSatisfy(\.isHexDigit) else {
                        throw Refusal(text: "takes a color, and `\(c)` is no hex color: write it `#rrggbb` or `#rrggbbaa`")
                    }
                    style = scope.style ?? Style()
                } else {
                    guard let s = scope.style else {
                        throw Refusal(text: "reads the color `\(c)` in a movie's style, and there is none here: give a movie, or write the color in hex, as `#e05a3a`")
                    }
                    guard s.has(c) else {
                        throw Refusal(text: "takes a color, and `\(c)` is neither a color of style `\(s.name)` nor a hex color (it has: \(s.palette.keys.sorted().joined(separator: ", ")))")
                    }
                    style = s
                }
                do {
                    return .word(try Shade.of(c, depth: depth * scope.lightRead.amount, style: style))
                } catch let e as LivenError {
                    throw Refusal(text: "takes a color and a depth: \(e.description)")
                }
            }),
            ("join", Function(signature: "join(a, b, …)", gives: "one word of its values in order, a number or a point written as Bingo writes it") { v, _ in
                guard !v.isEmpty else { throw Refusal(text: "takes one value or more, not nothing") }
                return .word(v.map(\.text).joined())
            }),
            ("clamp", Function(signature: "clamp(x, lo, hi)", gives: "`x`, held from `lo` to `hi`") { v, _ in
                let n = try numbers(v, 3, "three numbers")
                return .number(clamped(n[0], n[1], n[2]))
            }),
        ]
        return Dictionary(uniqueKeysWithValues: list)
    }()

    /// The order `liven bingo` lists the functions in, Table T02's.
    static let functionOrder = ["polar", "turn", "spread", "stagger", "grid", "rand", "sin", "cos", "tan", "abs", "min", "max", "mix", "shade", "clamp", "remap", "round", "floor", "ceil", "fract", "sqrt", "exp", "len",
                                "x", "y", "angle", "unit", "dot", "cross", "gauss", "superellipse", "facing", "dist", "z", "rotx", "roty", "rotz", "project", "turning", "turned", "transform", "moved", "inverse", "smooth", "pulse", "mod", "pow", "sign", "noise", "ease",
                                "asin", "acos", "atan", "atan2", "hypot", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh", "log", "log2", "log10", "exp2", "cbrt", "trunc", "deg", "rad", "step", "wrap",
                                "join", "format", "shot_length", "material", "jaunt", "hang", "trip_time", "count", "item", "total", "most", "least", "column"]

    // MARK: - The listing

    /// What `liven bingo` prints and the assistant's instructions carry: the grammar, the names, the functions,
    /// `each`, the `bingo` block, the escape and a worked ring (List L01).
    public static let listing: [String] = {
        var lines = [
            "Bingo: a value written as a string that starts with `=` is worked out when the file is read, or in each frame under `frame`.",
            "",
            "Grammar:",
            "  numbers      12, 0.5, .5, 1e-05",
            "  points       [x, y], which add, subtract, and scale by a number",
            "  points in depth  [x, y, z], which add, subtract and scale by a number; x right, y up, z toward the viewer",
            "  lists        [a, b, c], any values, taken apart by place: v[0]; a point is a list of two numbers, so p[0] is its x",
            "  words        'text' in quotes, compared by == and != alone; a word is no number, so it adds to nothing",
            "  operators    + - * /, unary -, parentheses",
            "  comparisons  < <= > >= == !=, giving 1 or 0",
            "  choice       if <cond> then <a> else <b>, a cond not 0 is true",
            "  calls        name(a, b, …)",
            "  total        sum(k, count, formula): formula worked out with k from 0 to count - 1, and added;",
            "               numbers alone or points alone, count a whole number of 0 or more",
            "  list         list(k, count, formula): formula worked out with k from 0 to count - 1, and the values kept in order,",
            "               as `[f(0), f(1), …]` written out: `list(k, 24, ring(15 * k))`; never write a long list out by hand",
            "  ago          ago(s, formula): formula worked out as of s seconds before now, in a `frame` or `step` formula",
            "  at_time      at_time(time, formula): formula worked out as of `time` in seconds, in a `frame` or `step` formula",
            "",
            "Names:",
            "  i, n         the copy and the count, under `each`",
            "  let names    the file's own, from its `bingo` block",
            "  beats        the movie's beats, by name: `= snap + i * 0.05`",
            "  frame_w, frame_h   the frame's size",
            "  light_from   the direction toward the light, [x, y, z] unit, x right, y up, z toward the viewer",
            "  light_amount how deep the light's shade is, 0 to 1",
            "  light_sky    the scene's sky, a hex word",
            "  light_shine  how strong a shine is, 0 to 1: a use's own `shine`, else its light's",
            "               (on a panel, the manner's fixed light: the upper left, amount 1, the ground as sky, shine 0.5)",
            "  pi",
            "  lists        the movie's data, by name, read by the list functions: `count(team)`, `column(team, 'score')`",
            "  t            the thing's time in seconds, in a `frame` formula: the movie's, or its group's `clock`'s",
            "  pose         what the acts give the key now, in a `frame` formula",
            "",
            "Functions (angles in degrees, y grows downward):",
        ]
        // The column every function's line is set to; a longer signature runs past it, its two spaces kept, so a new
        // function's long signature never moves the column the others line up at.
        let width = 23
        for name in functionOrder {
            let f = functions[name]!
            let signature = f.signature.count < width ? f.signature.padding(toLength: width, withPad: " ", startingAt: 0) : f.signature
            lines.append("  " + signature + "  " + f.gives)
        }
        lines += [
            "  ease's first value is a curve's name in quotes, as `ease('out-cubic', t / 2)`; a spring or a bezier has no spelling here.",
            "  format's second value is a format's name in quotes: `format(1204, 'count')` is '1,204', whatever the Mac's region.",
            "  mix of two colors, each a role of the style's palette or a hex color, is a hex color: `mix('ink', 'blue', i / (n - 1))`.",
            "",
            "Words: a formula that gives a word lands on a key that takes one, worked out when the file is read, so each copy may",
            "  have its own: `color`, `stroke`, `text`, `font`, `case`, `kind`, a draw's `pen`, an act's `ease`, a cast member's `with`.",
            "  `text = \"= join('Score: ', format(score, 'count'))\"`, `color = \"= if mod(i, 2) == 0 then 'blue' else 'ink'\"`.",
            "  A key that names a thing is written as it stands, never by a formula: `id`, `in`, `on`, `clip`, `trace`, `cast-member`,",
            "  `of`, a move's `along`, `behave`. A row's word reaches a formula in quotes: `if '$team' == 'red' then 1 else 0`.",
            "",
            "each = n on a [[shape]] or a group makes n copies of it, with i from 0 to n - 1; an `id` names them",
            "  <id>-1 to <id>-n, and they take consecutive places in the draw order and in `index`.",
            "each = \"team\" names a list under the movie's [data] and makes one copy per item or row, n the count;",
            "  each copy's `$score` and `$name` are its row's fields, and a plain list's item is `$item`, filled before",
            "  anything else reads the copy: `size = [40, \"= $score * 6\"]`, `text = \"$name\"`, `text = \"$score%\"`.",
            "",
            "The bingo block, a top-level string of `let` and `fn` lines, # for comments:",
            "  bingo = \"\"\"",
            "  let r = 300",
            "  fn odd(k) = k - 2 * floor(k / 2)",
            "  \"\"\"",
            "  A `let` or `fn` may take a function's name; in that file the name is its own.",
            "  Never declare again what is built in: no `fn` of a built-in's name, and none that gives what a built-in gives,",
            "  as `fn dot2(a, b) = x(a) * x(b) + y(a) * y(b)` gives `dot(a, b)`. `liven check` notes each one; call the built-in.",
            "  A `fn` may give a list its caller takes apart by place: `fn leg(a) = [hip(a), knee(a), ankle(a)]`, then `leg(t)[1]`.",
            "",
            "A text that begins with = is written ==: `text = \"== 4\"` draws `= 4`.",
            "",
            "Read in each frame: frame = { at, size, tilt, opacity } on a [[shape]] or a group (a group takes no size),",
            "  each a formula worked out in every frame from `t`, `pose` and where other things stand:",
            "  at('name', k)     where a thing stands, in the reader's space; `k`, optional, is its copy from 0",
            "  size('name', k)   its width and height",
            "  tilt('name', k)   its angle",
            "  land('name', k)   when its arrival ends, in seconds",
            "  leave('name', k)  when it leaves the frame",
            "  A name is quoted, a thing's `id` or a group's name; a thing may not read itself, through others or not.",
            "  A copy may be a sum's index: `sum(k, 4, at('boid', k)) * 0.25` is where four boids' center is.",
            "  vel('name', k)    how fast it moves, a point in px/s; `vel()`, as `stretch()`, `squash()` and `impact()`, reads the thing it is on",
            "  accel('name', k)  how fast its speed changes, a point in px/s²",
            "  carry('name', k)  where its soft body carries on past its motion, a share of its size by its material's give and ring",
            "  rolled('name', k) how far it has turned rolling since it was first drawn, in degrees, clockwise as it goes right",
            "  hit('a', ka, 'b', kb)       when two colliding things first touched; the movie's end + 1 if never",
            "  overlaps('a', ka, 'b', kb)  1 while their bodies overlap now, else 0",
            "  along('name', f, k)    the point a share f of the way along its outline, in the reader's space; f wraps round a closed outline",
            "  heading('name', f, k)  the direction its outline runs there, in degrees, as `tilt` takes it",
            "  length('name', k)      its outline's length in px: `along('track', t * 120 / length('track'))` goes 120 px a second",
            "  joint('part')            a part's joint of a use of a member in depth, its place in the world, [x, y, z]; `<use>/<part>` in a movie",
            "  joint_seen('part', p)    where the camera draws the joint, or the point in depth `p` of the part's space, in the reader's space",
            "  joint_turn('part')       the part's turn in the world, a turn; joint_frame('part'), its transform in the world",
            "  world('name')            where a thing stands in the world, [x, y, z], y up: a thing on the picture plane at z = 0,",
            "                           a card, a billboard or a held thing where its standing puts its `at`, a use in depth its joint",
            "  A turn, made by turning([x, y, z]) or turning(axis, a), composes with a turn by `*`, `x * y` doing `y` first, and a",
            "  transform, made by transform(at, r), with a transform; neither takes any other arithmetic, nor is compared.",
            "  ago(0.2, at('leader'))      where the leader stood 0.2 s ago: a follower; a thing may read its own past only if simulated",
            "  echo = { count = 6, gap = 0.04, fade = true } on a [[shape]] or a group draws its earlier selves behind it",
            "",
            "Physics: a thing is simulated from `from` on, its place worked out step by step and kept when the file is read.",
            "  [physics]    gravity = [0, 1800], rate = 120 (steps a second), walls = true or [\"bottom\", \"left\", \"right\"]",
            "  physics = { from, mass, gravity, drag, spring, collide, body, flock, pushed, state, step } on a [[shape]] or a group",
            "  spring = { to = \"anchor\", stiffness = 50, damping = 5, length = 0 }; collide = { bounce = 0.5, friction = 0.2 }",
            "  flock = { radius = 120, separation = 1, alignment = 1, cohesion = 1, speed }; pushed = false: moved by its acts, colliding",
            "  state = { heat = 0 }: its own values; step = { heat = \"= heat + dt\" }: formulas replacing place, velocity or a state value",
            "  In a step formula: dt, the step's length; t; place and velocity, in the frame's pixels; each state value by name;",
            "  pose, what the forces gave the key this step; all as the step before ended. Readers read a step ago.",
            "",
            "A ring of 16:",
            "  [[shape]]",
            "  each = 16",
            "  at = \"= polar(300, turn(i / n))\"",
            "",
            "Its sparks falling a parabola after one second:",
            "  frame = { at = \"= pose + (if t > 1 then [0, 130 * (t - 1) * (t - 1)] else [0, 0])\" }",
        ]
        return lines
    }()
}

extension Bingo {
    /// A table by symbol that finds a name by its number (`Symbol.id`) and never hashes its text or runs `Hasher`:
    /// open addressing over a power-of-two run of slots, the slot a multiplicative mix of the number, at most three
    /// quarters full. A `Dictionary` keyed by `Symbol` pays a whole SipHash for every lookup, and the evaluator looks
    /// up a name in the `let`s, the `fn`s, the beats and the kept values at every read of one, on every worker at once.
    ///
    /// A node cannot hold the slot of what it names instead: one parsed tree is shared by every program that writes
    /// the same text (`ParseMemo`), each with its own `let`s, so the lookup stays a table and only its key changes.
    ///
    /// It is written in this file, beside the evaluator that reads it: the build optimizes file by file, and a
    /// generic type in a file of its own is called through its witness from every other file, unspecialized, which
    /// read half again slower than the dictionary it replaced. Its slots are one buffer behind one reference, nil
    /// while it is empty, so a scope or a program that holds it costs a copy no more than the dictionary did.
    struct SymbolMap<Value> {
        struct Slot {
            /// The symbol's number, -1 where the slot holds nothing.
            var id: Int
            var value: Value?
        }
        struct Header {
            var mask: Int
            var count: Int
        }
        final class Slots: ManagedBuffer<Header, Slot> {
            deinit {
                _ = withUnsafeMutablePointers { h, e in e.deinitialize(count: h.pointee.mask + 1) }
            }
        }
        private var slots: Slots?

        init() {}

        init(minimumCapacity: Int) {
            if minimumCapacity > 0 { grow(to: minimumCapacity) }
        }

        init(_ table: [Symbol: Value]) {
            self.init(minimumCapacity: table.count)
            for (s, v) in table { self[s] = v }
        }

        /// Read through the header's pointer: `ManagedBuffer.header` read as a property is checked for exclusive
        /// access at run time.
        var count: Int { slots?.withUnsafeMutablePointerToHeader { $0.pointee.count } ?? 0 }
        private var capacity: Int { slots?.withUnsafeMutablePointerToHeader { $0.pointee.mask + 1 } ?? 0 }
        var isEmpty: Bool { count == 0 }

        private static func slot(_ id: Int, _ mask: Int) -> Int {
            Int(truncatingIfNeeded: (UInt(bitPattern: id) &* 0x9E37_79B9_7F4A_7C15) >> 32) & mask
        }

        /// Slots for `size` entries, empty, or a copy of `old`'s where it is given, which must be of that size.
        private static func make(_ size: Int, copying old: Slots? = nil) -> Slots {
            let held = old?.withUnsafeMutablePointerToHeader { $0.pointee.count } ?? 0
            let made = unsafeDowncast(Slots.create(minimumCapacity: size) { _ in Header(mask: size - 1, count: held) }, to: Slots.self)
            made.withUnsafeMutablePointerToElements { e in
                if let old {
                    old.withUnsafeMutablePointerToElements { oe in e.initialize(from: oe, count: size) }
                } else {
                    e.initialize(repeating: Slot(id: -1, value: nil), count: size)
                }
            }
            return made
        }

        subscript(symbol: Symbol) -> Value? {
            get {
                guard let slots else { return nil }
                let id = symbol.id
                return slots.withUnsafeMutablePointers { h, e -> Value? in
                    let mask = h.pointee.mask
                    var i = Self.slot(id, mask)
                    while true {
                        let k = e[i].id
                        if k == id { return e[i].value }
                        if k < 0 { return nil }
                        i = (i + 1) & mask
                    }
                }
            }
            set {
                guard let newValue else { remove(symbol); return }
                if (count + 1) * 4 > capacity * 3 { grow(to: count + 1) }
                if !isKnownUniquelyReferenced(&slots) { grow(to: capacity * 3 / 4) }
                let id = symbol.id
                slots!.withUnsafeMutablePointers { h, e in
                    let mask = h.pointee.mask
                    var i = Self.slot(id, mask)
                    while true {
                        let k = e[i].id
                        if k == id { e[i].value = newValue; return }
                        if k < 0 { e[i] = Slot(id: id, value: newValue); h.pointee.count += 1; return }
                        i = (i + 1) & mask
                    }
                }
            }
        }

        func contains(_ symbol: Symbol) -> Bool {
            guard let slots else { return false }
            let id = symbol.id
            return slots.withUnsafeMutablePointers { h, e -> Bool in
                let mask = h.pointee.mask
                var i = Self.slot(id, mask)
                while true {
                    let k = e[i].id
                    if k == id { return true }
                    if k < 0 { return false }
                    i = (i + 1) & mask
                }
            }
        }

        /// The slots made again, a power of two `wanted` fills no more than three quarters of, every entry placed
        /// again: to grow, and to copy before a write where another map shares them.
        private mutating func grow(to wanted: Int) {
            var size = 4
            while size * 3 < wanted * 4 { size *= 2 }
            if let old = slots, capacity == size {
                // A copy at the same size: the slots as they stand, every entry where it was.
                slots = Self.make(size, copying: old)
                return
            }
            let made = Self.make(size)
            if let old = slots {
                old.withUnsafeMutablePointers { oh, oe in
                    made.withUnsafeMutablePointers { h, e in
                        let mask = size - 1
                        for k in 0 ... oh.pointee.mask where oe[k].id >= 0 {
                            var i = Self.slot(oe[k].id, mask)
                            while e[i].id >= 0 { i = (i + 1) & mask }
                            e[i] = oe[k]
                            h.pointee.count += 1
                        }
                    }
                }
            }
            slots = made
        }

        /// `symbol` taken out, the run after it placed again so every lookup still meets its entry before a gap.
        private mutating func remove(_ symbol: Symbol) {
            guard contains(symbol) else { return }
            if !isKnownUniquelyReferenced(&slots) { grow(to: capacity * 3 / 4) }
            let id = symbol.id
            slots!.withUnsafeMutablePointers { h, e in
                let mask = h.pointee.mask
                var i = Self.slot(id, mask)
                while e[i].id != id { i = (i + 1) & mask }
                e[i] = Slot(id: -1, value: nil)
                h.pointee.count -= 1
                var j = (i + 1) & mask
                while e[j].id >= 0 {
                    let moved = e[j]
                    e[j] = Slot(id: -1, value: nil)
                    var k = Self.slot(moved.id, mask)
                    while e[k].id >= 0 { k = (k + 1) & mask }
                    e[k] = moved
                    j = (j + 1) & mask
                }
            }
        }
    }
}
