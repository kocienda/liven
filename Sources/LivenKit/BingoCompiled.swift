import Foundation

/// The token every scope holding one `kept` table carries (`Bingo.Scope.keptToken`), made with the table by
/// `keepingLets()` and dropped with it. The scopes that share one read the same program, beats, frame, lists, light and
/// kept values, so their formulas share one flat program, which the token makes the first time it is asked and holds.
final class KeptToken: @unchecked Sendable {
    private let lock = NSLock()
    private var made: Bingo.Compiled?
    /// The `fn`s whose calls with numbers are kept (`Program.keepableFunctions`), and the answers kept so far.
    let fns: Set<Bingo.Symbol>
    private var calls: [Call: Bingo.Value] = [:]
    private var callLock = os_unfair_lock()

    /// One call of a kept `fn`: its name and the numbers it was given.
    struct Call: Hashable {
        let fn: Bingo.Symbol
        let numbers: [Double]
    }

    /// The most answers a token keeps, past which a call is worked out where it is made.
    static let callsCap = 200_000

    init(fns: Set<Bingo.Symbol> = []) { self.fns = fns }

    /// The kept answer of `call`, if it was worked out before.
    func answer(_ call: Call) -> Bingo.Value? {
        os_unfair_lock_lock(&callLock)
        defer { os_unfair_lock_unlock(&callLock) }
        return calls[call]
    }

    /// Keeps `value` as the answer of `call`.
    func keep(_ value: Bingo.Value, for call: Call) {
        os_unfair_lock_lock(&callLock)
        defer { os_unfair_lock_unlock(&callLock) }
        if calls.count < Self.callsCap { calls[call] = value }
    }

    /// The flat program of the scopes that carry this token, made from `scope`, one of them, the first time.
    func compiled(_ scope: Bingo.Scope) -> Bingo.Compiled {
        lock.lock()
        defer { lock.unlock() }
        if let made { return made }
        let c = Bingo.Compiled(scope: scope)
        made = c
        return c
    }
}

/// Whether a load works its `frame` formulas out as flat programs (`Bingo.Compiled`) where it can, read on the loading
/// thread when a `Scene` is made and kept as `Scene.compiles`, as `FrameKeeping` is. On by default; a test withholds it
/// to compare the flat program with the tree, value for value, or forces it on for things that rest throughout, whose
/// formulas a load otherwise leaves on the tree since each is worked out once. Nothing in the app or the command sets it.
enum BingoCompiling {
    private static let offSlot = "liven.bingo-compiling-off"
    private static let forcedSlot = "liven.bingo-compiling-forced"

    /// Whether a load made on this thread now works its formulas out flat.
    static var isOn: Bool { Thread.current.threadDictionary[offSlot] == nil }
    /// Whether a load made on this thread now gives a flat program to the formulas of things that rest throughout too.
    static var isForced: Bool { Thread.current.threadDictionary[forcedSlot] != nil }

    /// Runs `body` with every load it makes on this thread working its formulas out on the tree alone.
    static func withheld<T>(_ body: () throws -> T) rethrows -> T { try with(offSlot, body) }

    /// Runs `body` with every load it makes on this thread giving a flat program to every formula that can have one.
    static func forced<T>(_ body: () throws -> T) rethrows -> T { try with(forcedSlot, body) }

    private static func with<T>(_ slot: String, _ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = true
        defer { if outer == nil { dictionary.removeObject(forKey: slot) } }
        return try body()
    }
}

extension Bingo {
    /// One program's flat form: its `let`s, its `fn`s and the `frame` formulas of the scopes that share one kept table,
    /// each a routine of instructions over numbered registers, worked out with no scope copied, no dictionary read by a
    /// name and no tree walked. It gives exactly what the tree (`Context`) gives or nothing: at anything it cannot do
    /// exactly, when compiled or while running, it yields, and the caller works the formula out on the tree, which
    /// gives the value or the refusal in today's words. Its arithmetic is the tree's own: the operators of `arithmetic`
    /// and the numeric bodies the built-ins call.
    ///
    /// What the scopes share is read once from the first and folded in: each kept `let`'s value, the beats, `pi`, the
    /// frame's size and the light. What differs between them, `i` and `n`, a moving param and what a frame gives, is
    /// read when a routine runs.
    final class Compiled: @unchecked Sendable {
        /// An instruction. Registers are numbered from the routine's window; an index into one of the routine's tables
        /// names a constant, a callee, an expression, a function, a symbol, a list of registers, a curve or a text.
        enum Op {
            case constant(Int, Int)
            case time(Int)
            case pose(Int)
            case place(Int)
            /// `i`, or `n` where true.
            case copy(Int, Bool)
            case param(Int, Int)
            case letValue(Int, Int)
            case move(Int, Int)
            case negate(Int, Int)
            case binary(Int, Arith, Int, Int)
            case compare(Int, Comparison, Int, Int)
            case point(Int, Int, Int)
            case list(Int, Int)
            case index(Int, Int, Int)
            /// Jump to the instruction when the register is 0; a register that holds no number yields.
            case jumpIfZero(Int, Int)
            case jump(Int)
            /// An `if`'s taken value against how its other branch is written: whether it is written as a number and
            /// whether as a word (`Bingo.givesNumber`, `givesWord`).
            case sameKind(Int, Bool, Bool)
            /// A built-in called on its numeric body, its values in consecutive registers: the native, the first
            /// register, the count, and the function to call boxed where the values are not of the kinds it takes.
            case native(Int, Native, Int, Int, Int)
            case boxed(Int, Int, Int, Int)
            case call(Int, Int, Int, Int)
            case ease(Int, Int, Int)
            case format(Int, Int, Int)
            /// An expression worked out on the tree, at a formula's or a `let`'s own level, where no `fn`'s
            /// parameter is bound.
            case tree(Int, Int)
            case yield
            case finite(Int)
        }

        enum Arith { case add, subtract, multiply, divide }
        enum Comparison { case less, lessOrEqual, greater, greaterOrEqual, equal, notEqual }

        /// The built-ins called on their numeric bodies (`Bingo.polarPoint` and the rest).
        enum Native {
            case sin, cos, abs, round, floor, ceil, fract, sqrt, exp, sign, min, max, clamp, remap, pulse, polar, turn
            case mix, len, x, y, z, rotx, roty, rotz, project, smooth, pow, mod, dist, dot, angle, unit

            static let byName: [String: Native] = [
                "sin": .sin, "cos": .cos, "abs": .abs, "round": .round, "floor": .floor, "ceil": .ceil, "fract": .fract,
                "sqrt": .sqrt, "exp": .exp, "sign": .sign, "min": .min, "max": .max, "clamp": .clamp, "remap": .remap,
                "pulse": .pulse, "polar": .polar, "turn": .turn, "mix": .mix, "len": .len, "x": .x, "y": .y, "z": .z,
                "rotx": .rotx, "roty": .roty, "rotz": .rotz, "project": .project, "smooth": .smooth, "pow": .pow,
                "mod": .mod, "dist": .dist, "dot": .dot, "angle": .angle, "unit": .unit,
            ]
        }

        /// One routine: a formula's, a `let`'s or a `fn`'s, with its window of registers and its tables.
        final class Routine {
            let code: [Op]
            /// How many registers its window holds; a `fn`'s parameters are its first.
            let width: Int
            let result: Int
            let constants: [Value]
            let callees: [Routine]
            let expressions: [Expression]
            let functions: [Function]
            let symbols: [Symbol]
            let lists: [[Int]]
            let curves: [Curve]
            let texts: [String]
            /// A `fn`'s number among the program's, for the mark that it is being worked out; -1 for any other.
            let fn: Int
            /// Whether it holds a `tree` instruction itself, or a `fn` it calls does.
            let holdsTree: Bool
            /// The `let`s it reads, itself and through the `fn`s it calls.
            let lets: Set<Int>

            init(_ b: Builder, result: Int, fn: Int) {
                code = b.code
                width = b.width
                self.result = result
                constants = b.constants
                callees = b.callees
                expressions = b.expressions
                functions = b.functions
                symbols = b.symbols
                lists = b.lists
                curves = b.curves
                texts = b.texts
                self.fn = fn
                holdsTree = b.holdsTree || b.callees.contains { $0.holdsTree }
                lets = b.callees.reduce(into: b.lets) { $0.formUnion($1.lets) }
            }
        }

        /// A routine as it is written: its instructions, its window and its tables.
        struct Builder {
            var code: [Op] = []
            var width = 0
            var constants: [Value] = []
            var callees: [Routine] = []
            var expressions: [Expression] = []
            var functions: [Function] = []
            var symbols: [Symbol] = []
            var lists: [[Int]] = []
            var curves: [Curve] = []
            var texts: [String] = []
            var holdsTree = false
            var lets: Set<Int> = []

            mutating func register() -> Int {
                width += 1
                return width - 1
            }

            struct Mark {
                let code, constants, callees, expressions, functions, symbols, lists, curves, texts: Int
                let holdsTree: Bool
                let lets: Set<Int>
            }

            var mark: Mark {
                Mark(code: code.count, constants: constants.count, callees: callees.count, expressions: expressions.count,
                     functions: functions.count, symbols: symbols.count, lists: lists.count, curves: curves.count,
                     texts: texts.count, holdsTree: holdsTree, lets: lets)
            }

            mutating func rollBack(to m: Mark) {
                code.removeLast(code.count - m.code)
                constants.removeLast(constants.count - m.constants)
                callees.removeLast(callees.count - m.callees)
                expressions.removeLast(expressions.count - m.expressions)
                functions.removeLast(functions.count - m.functions)
                symbols.removeLast(symbols.count - m.symbols)
                lists.removeLast(lists.count - m.lists)
                curves.removeLast(curves.count - m.curves)
                texts.removeLast(texts.count - m.texts)
                holdsTree = m.holdsTree
                lets = m.lets
            }

            mutating func constant(_ v: Value) -> Int {
                let to = register()
                constants.append(v)
                code.append(.constant(to, constants.count - 1))
                return to
            }

            mutating func yielding() -> Int {
                code.append(.yield)
                return register()
            }
        }

        /// A formula's routine in its program, as a `Kept` holds it: found with no look-up when a frame works the
        /// formula out.
        struct Link {
            let compiled: Compiled
            let routine: Routine
        }

        let program: Program
        /// The values of the kept `let`s, folded in where they are read.
        private let keptValues: [Symbol: Value]
        private let beats: [Symbol: Double]
        private let frame: (w: Double, h: Double)?
        private let lightValues: [Reserved: Value]
        private let listNames: Set<String>
        /// The token the `let`s kept for a moment are kept under in a pass (`FrameLetMemo`), as the tree keeps them.
        let frameLets: FrameLets?
        /// Every `let` by number: its symbol, whether it is kept for a moment, and its routine, nil for a kept one.
        let letSymbols: [Symbol]
        let letMoment: [Bool]
        private(set) var letRoutines: [Routine?] = []
        private let letNumbers: [Symbol: Int]
        private let lock = NSLock()
        private var fnRoutines: [Symbol: Routine?] = [:]
        private var fnBusy: Set<Symbol> = []
        private var fnCount = 0
        private var formulas: [ObjectIdentifier: Routine?] = [:]

        init(scope: Scope) {
            program = scope.program
            keptValues = scope.kept
            beats = scope.beatIndex
            frame = scope.frame
            var light: [Reserved: Value] = [:]
            for r in [Reserved.lightFrom, .lightAmount, .lightSky, .lightShine] { light[r] = scope.lightValue(r) }
            lightValues = light
            listNames = Set(scope.lists.keys)
            frameLets = scope.frameLets
            let symbols = scope.program.lets.keys.sorted().map { Symbol($0) }
            letSymbols = symbols
            letNumbers = Dictionary(uniqueKeysWithValues: symbols.enumerated().map { ($1, $0) })
            letMoment = symbols.map { scope.frameLets?.names.contains($0) ?? false }
            var routines: [Routine?] = []
            for s in symbols {
                guard keptValues[s] == nil, let l = program.letIndex[s] else { routines.append(nil); continue }
                var b = Builder()
                let r = operand(l.body, &b, params: nil)!
                routines.append(Routine(b, result: r, fn: -1))
            }
            letRoutines = routines
        }

        /// The link of `kept`'s formula, compiled the first time it is asked; nil where the formula is worked out on
        /// the tree: it reads another thing or another moment, or its scope carries no token.
        static func link(for kept: Kept) -> Link? {
            guard kept.window == nil, let token = kept.scope.keptToken, !kept.callsReaders, !kept.readsMoment else { return nil }
            let c = token.compiled(kept.scope)
            guard let routine = c.routine(for: kept.expression) else { return nil }
            return Link(compiled: c, routine: routine)
        }

        /// The routine of a formula of this program.
        func routine(for e: Expression) -> Routine? {
            lock.lock()
            defer { lock.unlock() }
            let id = ObjectIdentifier(e)
            if let known = formulas[id] { return known }
            var b = Builder()
            let r = operand(e, &b, params: nil)!
            // The routine holds the expression, so its identifier is given to no other while it is kept.
            b.expressions.append(e)
            let routine = Routine(b, result: r, fn: -1)
            formulas[id] = routine
            return routine
        }

        // MARK: - Compiling

        /// `e` compiled at a formula's or a `let`'s own level (`params` nil), where what cannot be flat is worked out on
        /// the tree, or in a `fn`'s body of `params` parameters, where it leaves the `fn` on the tree: the register
        /// that holds its value.
        private func operand(_ e: Expression, _ b: inout Builder, params: Int?) -> Int? {
            guard params == nil else { return compile(e, &b, params: params) }
            let m = b.mark
            if let r = compile(e, &b, params: nil) { return r }
            b.rollBack(to: m)
            let to = b.register()
            b.expressions.append(e)
            b.code.append(.tree(to, b.expressions.count - 1))
            b.holdsTree = true
            return to
        }

        private func compile(_ e: Expression, _ b: inout Builder, params: Int?) -> Int? {
            switch e.kind {
            case .number(let d):
                return b.constant(.number(d))
            case .quoted(let s):
                return b.constant(.word(s))
            case .name(let s):
                return name(s, &b)
            case .local(let slot, _):
                // A `fn`'s parameter is its register; a `sum`'s index is the tree's.
                guard let params, slot < params else { return nil }
                return slot
            case .reserved(let r):
                return reserved(r, &b)
            case .point(let x, let y):
                guard let a = operand(x, &b, params: params), let c = operand(y, &b, params: params) else { return nil }
                let to = b.register()
                b.code.append(.point(to, a, c))
                return to
            case .list(let parts):
                var regs: [Int] = []
                for p in parts {
                    guard let r = operand(p, &b, params: params) else { return nil }
                    regs.append(r)
                }
                let to = b.register()
                b.lists.append(regs)
                b.code.append(.list(to, b.lists.count - 1))
                return to
            case .index(let v, let k):
                guard let a = operand(v, &b, params: params), let c = operand(k, &b, params: params) else { return nil }
                let to = b.register()
                b.code.append(.index(to, a, c))
                return to
            case .negate(let x):
                guard let a = operand(x, &b, params: params) else { return nil }
                let to = b.register()
                b.code.append(.negate(to, a))
                return to
            case .binary(let op, let x, let y):
                guard let a = operand(x, &b, params: params), let c = operand(y, &b, params: params) else { return nil }
                let arith: Arith
                switch op {
                case "+": arith = .add
                case "-": arith = .subtract
                case "*": arith = .multiply
                case "/": arith = .divide
                default: return nil
                }
                let to = b.register()
                b.code.append(.binary(to, arith, a, c))
                return to
            case .compare(let op, let x, let y):
                guard let a = operand(x, &b, params: params), let c = operand(y, &b, params: params) else { return nil }
                let comparison: Comparison
                switch op {
                case "<": comparison = .less
                case "<=": comparison = .lessOrEqual
                case ">": comparison = .greater
                case ">=": comparison = .greaterOrEqual
                case "==": comparison = .equal
                default: comparison = .notEqual
                }
                let to = b.register()
                b.code.append(.compare(to, comparison, a, c))
                return to
            case .choose(let c, let x, let y):
                guard let cond = operand(c, &b, params: params) else { return nil }
                let to = b.register()
                let skip = b.code.count
                b.code.append(.yield)
                guard let a = operand(x, &b, params: params) else { return nil }
                b.code.append(.move(to, a))
                b.code.append(.sameKind(to, Bingo.givesNumber(y, program), Bingo.givesWord(y, program)))
                let over = b.code.count
                b.code.append(.yield)
                b.code[skip] = .jumpIfZero(cond, b.code.count)
                guard let d = operand(y, &b, params: params) else { return nil }
                b.code.append(.move(to, d))
                b.code.append(.sameKind(to, Bingo.givesNumber(x, program), Bingo.givesWord(x, program)))
                b.code[over] = .jump(b.code.count)
                return to
            case .call(let callee, let args):
                return call(callee, args, &b, params: params)
            case .total, .gather, .moment:
                return nil
            }
        }

        /// A free name, read in `Context.name`'s order: a list's name, which is refused; a moving param; a `let`, kept or
        /// worked out; a beat; the thing's place; and anything else, a beat a host did not give or an unknown name, on
        /// the tree.
        private func name(_ s: Symbol, _ b: inout Builder) -> Int {
            if listNames.contains(s.text), program.letIndex[s] == nil { return b.yielding() }
            if s.text.hasPrefix("$") {
                let to = b.register()
                b.symbols.append(s)
                b.code.append(.param(to, b.symbols.count - 1))
                return to
            }
            if let n = letNumbers[s] {
                if let v = keptValues[s] { return b.constant(v) }
                let to = b.register()
                b.code.append(.letValue(to, n))
                b.lets.insert(n)
                return to
            }
            if let v = beats[s] { return b.constant(.number(v)) }
            if s == .place {
                let to = b.register()
                b.code.append(.place(to))
                return to
            }
            return b.yielding()
        }

        /// A name Bingo gives itself, read in `Context.reserved`'s order.
        private func reserved(_ r: Reserved, _ b: inout Builder) -> Int {
            if listNames.contains(r.text) { return b.yielding() }
            switch r {
            case .i, .n:
                let to = b.register()
                b.code.append(.copy(to, r == .n))
                return to
            case .t:
                let to = b.register()
                b.code.append(.time(to))
                return to
            case .pose:
                let to = b.register()
                b.code.append(.pose(to))
                return to
            case .pi, .frameW, .frameH:
                if let v = beats[r.symbol] { return b.constant(.number(v)) }
                if r == .pi { return b.constant(.number(Double.pi)) }
                if let frame { return b.constant(.number(r == .frameW ? frame.w : frame.h)) }
                return b.yielding()
            case .lightFrom, .lightAmount, .lightSky, .lightShine:
                if let v = beats[r.symbol] { return b.constant(.number(v)) }
                if let v = lightValues[r] { return b.constant(v) }
                return b.yielding()
            }
        }

        /// A call, as `Context.call` makes it: a reader is never flat; a file's own `fn` is its routine; `ease` and
        /// `format` with their quoted names; a built-in on its numeric body where it has one and else boxed; the list
        /// functions, the outline and pair readers, `vel`, `sum` and `shot_length` on the tree.
        private func call(_ callee: Callee, _ args: [Expression], _ b: inout Builder, params: Int?) -> Int? {
            if case .reader = callee.kind { return nil }
            if let fn = program.functionIndex[callee.symbol] {
                guard args.count == fn.params.count else { return b.yielding() }
                guard let routine = fnRoutine(callee.symbol) else { return nil }
                guard let from = values(args, &b, params: params) else { return nil }
                let to = b.register()
                b.callees.append(routine)
                b.code.append(.call(to, b.callees.count - 1, from, args.count))
                b.code.append(.finite(to))
                return to
            }
            switch callee.kind {
            case .reader, .list, .outline, .sum, .pair, .vel, .shotLength, .material, .jaunt, .hang, .tripTime, .route, .joint:
                return nil
            case .unknown:
                return b.yielding()
            case .ease:
                guard args.count == 2, case .quoted(let name) = args[0].kind, let curve = Curve.named(name) else { return b.yielding() }
                guard let a = operand(args[1], &b, params: params) else { return nil }
                let to = b.register()
                b.curves.append(curve)
                b.code.append(.ease(to, b.curves.count - 1, a))
                b.code.append(.finite(to))
                return to
            case .format:
                guard args.count == 2, case .quoted(let name) = args[1].kind, Bingo.formats.contains(name) else { return b.yielding() }
                guard let a = operand(args[0], &b, params: params) else { return nil }
                let to = b.register()
                b.texts.append(name)
                b.code.append(.format(to, b.texts.count - 1, a))
                return to
            case .builtIn(let f):
                guard let from = values(args, &b, params: params) else { return nil }
                let to = b.register()
                b.functions.append(f)
                if let native = Native.byName[callee.name] {
                    b.code.append(.native(to, native, from, args.count, b.functions.count - 1))
                } else {
                    b.code.append(.boxed(to, b.functions.count - 1, from, args.count))
                }
                b.code.append(.finite(to))
                return to
            }
        }

        /// `args` worked out in order into consecutive registers: the first.
        private func values(_ args: [Expression], _ b: inout Builder, params: Int?) -> Int? {
            var regs: [Int] = []
            for a in args {
                guard let r = operand(a, &b, params: params) else { return nil }
                regs.append(r)
            }
            let from = b.width
            for r in regs { b.code.append(.move(b.register(), r)) }
            return from
        }

        /// The routine of the file's `fn` `s`, its parameters its first registers; nil where its body is not all flat,
        /// or it reaches itself.
        private func fnRoutine(_ s: Symbol) -> Routine? {
            if let known = fnRoutines[s] { return known }
            guard let fn = program.functionIndex[s], !fnBusy.contains(s) else { return nil }
            fnBusy.insert(s)
            defer { fnBusy.remove(s) }
            var b = Builder()
            b.width = fn.params.count
            guard let r = compile(fn.body, &b, params: fn.params.count) else {
                fnRoutines[s] = .some(nil)
                return nil
            }
            let routine = Routine(b, result: r, fn: fnCount)
            fnCount += 1
            fnRoutines[s] = routine
            return routine
        }

        // MARK: - Running

        /// What a frame gives a formula: its time, its `pose` and `place`, whether the pass is strict, the use whose
        /// params it reads and how it reads them, and the pass's memo of the `let`s kept for a moment.
        struct Frame {
            let t: Double
            let pose: Value
            let place: Value?
            let strict: Bool
            let use: Int
            let param: ((Symbol) throws -> Value)?
            let memo: FrameLetMemo?
        }

        /// Where a use's values stand while its formulas are worked out on one thread in one pass: the registers, and
        /// each `let`'s value with its stamp, the moment's time for a `let` kept for a moment and the run's number for
        /// any other, so a `let` is worked out once for a moment or once for a run. Kept in the pass's memo by the
        /// program, the use and whether the pass is strict; never shared between threads.
        final class Row {
            let compiled: Compiled
            private(set) var registers: UnsafeMutablePointer<Value>
            private var capacity: Int
            private var lets: [Value]
            private var stamps: [UInt64]
            private var valid: [Bool]
            private var letBusy: [Bool]
            private var fnBusy: [Bool] = []
            /// The number of the run under way, one more for each formula worked out.
            private var run: UInt64 = 0
            /// Whether a formula of this row is being worked out: one met again while it is, through a param or the tree
            /// posing another thing of the use, is worked out on the tree.
            var running = false

            init(_ compiled: Compiled) {
                self.compiled = compiled
                capacity = 64
                registers = .allocate(capacity: capacity)
                registers.initialize(repeating: .number(0), count: capacity)
                let n = compiled.letSymbols.count
                lets = Array(repeating: .number(0), count: n)
                stamps = Array(repeating: 0, count: n)
                valid = Array(repeating: false, count: n)
                letBusy = Array(repeating: false, count: n)
            }

            deinit {
                registers.deinitialize(count: capacity)
                registers.deallocate()
            }

            private func ensure(_ n: Int) {
                guard n > capacity else { return }
                let grown = Swift.max(n, capacity * 2)
                let more = UnsafeMutablePointer<Value>.allocate(capacity: grown)
                more.moveInitialize(from: registers, count: capacity)
                (more + capacity).initialize(repeating: .number(0), count: grown - capacity)
                registers.deallocate()
                registers = more
                capacity = grown
            }

            /// `routine`, a formula's, worked out in `frame`: its value, or nil where it yields.
            func run(_ routine: Routine, _ kept: Kept, _ frame: Frame) -> Value? {
                guard !running else { return nil }
                running = true
                defer { running = false }
                run &+= 1
                guard exec(routine, 0, kept, frame) else { return nil }
                return registers[routine.result]
            }

            private static func finite(_ v: Value) -> Bool {
                switch v {
                case .number(let d): return d.isFinite
                case .point(let x, let y): return x.isFinite && y.isFinite
                case .point3(let x, let y, let z): return x.isFinite && y.isFinite && z.isFinite
                default: return true
                }
            }

            /// The `let` `n`'s value in this run, worked out where its stamp is not the frame's.
            private func letValue(_ n: Int, _ top: Int, _ kept: Kept, _ f: Frame) -> Value? {
                let moment = compiled.letMoment[n]
                let stamp = moment ? f.t.bitPattern : run
                if valid[n], stamps[n] == stamp { return lets[n] }
                var key: FrameLetMemo.Key?
                if moment, let memo = f.memo, let token = compiled.frameLets {
                    let k = FrameLetMemo.Key(lets: ObjectIdentifier(token), name: compiled.letSymbols[n], t: stamp, strict: f.strict, use: f.use)
                    if let v = memo.values[k] {
                        lets[n] = v; stamps[n] = stamp; valid[n] = true
                        return v
                    }
                    memo.hold(token)
                    key = k
                }
                guard !letBusy[n], let routine = compiled.letRoutines[n] else { return nil }
                letBusy[n] = true
                defer { letBusy[n] = false }
                guard exec(routine, top, kept, f) else { return nil }
                let v = registers[top + routine.result]
                lets[n] = v; stamps[n] = stamp; valid[n] = true
                if let key, let memo = f.memo { memo.values[key] = v }
                return v
            }

            private func exec(_ r: Routine, _ base: Int, _ kept: Kept, _ f: Frame) -> Bool {
                ensure(base + r.width)
                let code = r.code
                var pc = 0
                while pc < code.count {
                    switch code[pc] {
                    case .constant(let to, let k):
                        registers[base + to] = r.constants[k]
                    case .time(let to):
                        registers[base + to] = .number(f.t)
                    case .pose(let to):
                        registers[base + to] = f.pose
                    case .place(let to):
                        guard let p = f.place else { return false }
                        registers[base + to] = p
                    case .copy(let to, let isN):
                        guard let each = kept.scope.each else { return false }
                        registers[base + to] = .number(Double(isN ? each.n : each.i))
                    case .param(let to, let s):
                        guard let param = f.param, let v = try? param(r.symbols[s]) else { return false }
                        registers[base + to] = v
                    case .letValue(let to, let n):
                        guard let v = letValue(n, base + r.width, kept, f) else { return false }
                        registers[base + to] = v
                    case .move(let to, let from):
                        registers[base + to] = registers[base + from]
                    case .negate(let to, let a):
                        switch registers[base + a] {
                        case .number(let d): registers[base + to] = .number(-d)
                        case .point(let x, let y): registers[base + to] = .point(-x, -y)
                        case .point3(let x, let y, let z): registers[base + to] = .point3(-x, -y, -z)
                        default: return false
                        }
                    case .binary(let to, let op, let a, let c):
                        if case .number(let x) = registers[base + a], case .number(let y) = registers[base + c] {
                            let v: Double
                            switch op {
                            case .add: v = x + y
                            case .subtract: v = x - y
                            case .multiply: v = x * y
                            case .divide: v = x / y
                            }
                            guard v.isFinite else { return false }
                            registers[base + to] = .number(v)
                        } else {
                            let char: Character
                            switch op {
                            case .add: char = "+"
                            case .subtract: char = "-"
                            case .multiply: char = "*"
                            case .divide: char = "/"
                            }
                            guard let v = try? Bingo.arithmetic(char, registers[base + a], registers[base + c], at: 0), Row.finite(v) else { return false }
                            registers[base + to] = v
                        }
                    case .compare(let to, let op, let a, let c):
                        let yes: Bool
                        if case .number(let x) = registers[base + a], case .number(let y) = registers[base + c] {
                            switch op {
                            case .less: yes = x < y
                            case .lessOrEqual: yes = x <= y
                            case .greater: yes = x > y
                            case .greaterOrEqual: yes = x >= y
                            case .equal: yes = x == y
                            case .notEqual: yes = x != y
                            }
                        } else if case .word(let x) = registers[base + a], case .word(let y) = registers[base + c], op == .equal || op == .notEqual {
                            yes = (x == y) == (op == .equal)
                        } else {
                            return false
                        }
                        registers[base + to] = .number(yes ? 1 : 0)
                    case .point(let to, let a, let c):
                        let x = registers[base + a], y = registers[base + c]
                        if case .number(let u) = x, case .number(let v) = y {
                            guard u.isFinite, v.isFinite else { return false }
                            registers[base + to] = .point(u, v)
                        } else {
                            registers[base + to] = .list([x, y])
                        }
                    case .list(let to, let k):
                        let regs = r.lists[k]
                        if regs.count == 3, case .number(let x) = registers[base + regs[0]], case .number(let y) = registers[base + regs[1]],
                           case .number(let z) = registers[base + regs[2]] {
                            guard x.isFinite, y.isFinite, z.isFinite else { return false }
                            registers[base + to] = .point3(x, y, z)
                        } else {
                            registers[base + to] = .list(regs.map { registers[base + $0] })
                        }
                    case .index(let to, let v, let k):
                        guard case .number(let at) = registers[base + k], at >= 0, at == at.rounded() else { return false }
                        switch registers[base + v] {
                        case .list(let parts):
                            guard at < Double(parts.count) else { return false }
                            registers[base + to] = parts[Int(at)]
                        case .point(let x, let y):
                            guard at < 2 else { return false }
                            registers[base + to] = .number(at == 0 ? x : y)
                        case .point3(let x, let y, let z):
                            guard at < 3 else { return false }
                            registers[base + to] = .number(at == 0 ? x : at == 1 ? y : z)
                        default:
                            return false
                        }
                    case .jumpIfZero(let c, let target):
                        guard case .number(let d) = registers[base + c] else { return false }
                        if d == 0 {
                            pc = target
                            continue
                        }
                    case .jump(let target):
                        pc = target
                        continue
                    case .sameKind(let at, let otherNumber, let otherWord):
                        if case .word = registers[base + at] {
                            if otherNumber { return false }
                        } else if otherWord {
                            return false
                        }
                    case .native(let to, let native, let from, let count, let fn):
                        if let v = Row.native(native, registers + base + from, count) {
                            registers[base + to] = v
                        } else {
                            guard let v = boxed(r.functions[fn], base + from, count, kept) else { return false }
                            registers[base + to] = v
                        }
                    case .boxed(let to, let fn, let from, let count):
                        guard let v = boxed(r.functions[fn], base + from, count, kept) else { return false }
                        registers[base + to] = v
                    case .call(let to, let k, let from, let count):
                        let callee = r.callees[k]
                        if callee.fn >= fnBusy.count { fnBusy.append(contentsOf: repeatElement(false, count: callee.fn + 1 - fnBusy.count)) }
                        guard !fnBusy[callee.fn] else { return false }
                        let top = base + r.width
                        ensure(top + callee.width)
                        for j in 0..<count { registers[top + j] = registers[base + from + j] }
                        fnBusy[callee.fn] = true
                        let ok = exec(callee, top, kept, f)
                        fnBusy[callee.fn] = false
                        guard ok else { return false }
                        registers[base + to] = registers[top + callee.result]
                    case .ease(let to, let k, let a):
                        guard case .number(let x) = registers[base + a] else { return false }
                        registers[base + to] = .number(r.curves[k].value(x))
                    case .format(let to, let k, let a):
                        guard case .number(let x) = registers[base + a] else { return false }
                        registers[base + to] = .word(Bingo.formatted(x, r.texts[k]))
                    case .tree(let to, let k):
                        guard let v = try? kept.evaluate(expression: r.expressions[k], t: f.t, pose: f.pose, place: f.place,
                                                         read: Compiled.noRead, strict: f.strict, param: f.param, use: f.use) else { return false }
                        registers[base + to] = v
                    case .yield:
                        return false
                    case .finite(let at):
                        guard Row.finite(registers[base + at]) else { return false }
                    }
                    pc += 1
                }
                return true
            }

            /// A built-in called boxed, as the tree calls it, with the formula's scope: its value, or nil where it refuses.
            private func boxed(_ fn: Function, _ from: Int, _ count: Int, _ kept: Kept) -> Value? {
                var values: [Value] = []
                values.reserveCapacity(count)
                for j in 0..<count { values.append(registers[from + j]) }
                return try? fn.apply(values, kept.scope)
            }

            /// A built-in on its numeric body, where its values are of the kinds it takes and it would refuse none of
            /// them; nil otherwise, where it is called boxed.
            private static func native(_ native: Native, _ v: UnsafeMutablePointer<Value>, _ count: Int) -> Value? {
                func number(_ k: Int) -> Double? { if case .number(let d) = v[k] { return d } else { return nil } }
                func one() -> Double? { count == 1 ? number(0) : nil }
                switch native {
                case .sin: return one().map { .number(Bingo.sine($0)) }
                case .cos: return one().map { .number(Bingo.cosine($0)) }
                case .abs: return one().map { .number(Bingo.absolute($0)) }
                case .round: return one().map { .number(Bingo.nearest($0)) }
                case .floor: return one().map { .number(Bingo.below($0)) }
                case .ceil: return one().map { .number(Bingo.above($0)) }
                case .fract: return one().map { .number(Bingo.fraction($0)) }
                case .exp: return one().map { .number(Bingo.exponential($0)) }
                case .sign: return one().map { .number(Bingo.signum($0)) }
                case .turn: return one().map { .number(Bingo.turned($0)) }
                case .sqrt:
                    guard let x = one(), x >= 0 else { return nil }
                    return .number(Bingo.root(x))
                case .min, .max:
                    guard count >= 2, var m = number(0) else { return nil }
                    for k in 1..<count {
                        guard let x = number(k) else { return nil }
                        m = native == .min ? Bingo.least(m, x) : Bingo.greatest(m, x)
                    }
                    return .number(m)
                case .clamp:
                    guard count == 3, let x = number(0), let lo = number(1), let hi = number(2) else { return nil }
                    return .number(Bingo.clamped(x, lo, hi))
                case .remap:
                    guard count == 5, let x = number(0), let a = number(1), let b = number(2), let c = number(3), let d = number(4), a != b else { return nil }
                    return .number(Bingo.remapped(x, a, b, c, d))
                case .pulse:
                    guard count == 3, let x = number(0), let s = number(1), let l = number(2), l >= 0 else { return nil }
                    return .number(Bingo.pulsed(x, s, l))
                case .smooth:
                    guard count == 3, let lo = number(0), let hi = number(1), let x = number(2) else { return nil }
                    return .number(Bingo.smoothstep(lo, hi, x))
                case .pow:
                    guard count == 2, let a = number(0), let b = number(1) else { return nil }
                    return .number(Bingo.power(a, b))
                case .mod:
                    guard count == 2, let a = number(0), let b = number(1), b != 0 else { return nil }
                    return .number(Bingo.modulo(a, b))
                case .polar:
                    guard count == 2, let r = number(0), let a = number(1) else { return nil }
                    let p = Bingo.polarPoint(r, a)
                    return .point(p.x, p.y)
                case .mix:
                    guard count == 3, let f = number(2) else { return nil }
                    switch (v[0], v[1]) {
                    case (.number, .number), (.point, .point), (.point3, .point3): return Bingo.mix(v[0], v[1], f)
                    default: return nil
                    }
                case .len:
                    guard count == 1 else { return nil }
                    switch v[0] {
                    case .point(let x, let y): return .number(Bingo.len2(x, y))
                    case .point3(let x, let y, let z): return .number(Bingo.len3(x, y, z))
                    default: return nil
                    }
                case .x, .y:
                    guard count == 1 else { return nil }
                    switch v[0] {
                    case .point(let x, let y): return .number(native == .x ? x : y)
                    case .point3(let x, let y, _): return .number(native == .x ? x : y)
                    default: return nil
                    }
                case .z:
                    guard count == 1, case .point3(_, _, let z) = v[0] else { return nil }
                    return .number(z)
                case .rotx, .roty, .rotz:
                    guard count == 2, case .point3(let x, let y, let z) = v[0], let a = number(1) else { return nil }
                    let p = native == .rotx ? Bingo.rotatedX(x, y, z, a) : native == .roty ? Bingo.rotatedY(x, y, z, a) : Bingo.rotatedZ(x, y, z, a)
                    return .point3(p.x, p.y, p.z)
                case .project:
                    guard count == 1 || count == 2, case .point3(let x, let y, let z) = v[0] else { return nil }
                    var lift: Double?
                    if count == 2 {
                        guard let l = number(1) else { return nil }
                        lift = l
                    }
                    let p = Bingo.projected(x, y, z, lift: lift)
                    return .point(p.x, p.y)
                case .dist, .dot:
                    guard count == 2 else { return nil }
                    switch (v[0], v[1]) {
                    case (.point(let ax, let ay), .point(let bx, let by)):
                        return .number(native == .dist ? Bingo.dist2(ax, ay, bx, by) : Bingo.dot2(ax, ay, bx, by))
                    case (.point3(let ax, let ay, let az), .point3(let bx, let by, let bz)):
                        return .number(native == .dist ? Bingo.dist3(ax, ay, az, bx, by, bz) : Bingo.dot3(ax, ay, az, bx, by, bz))
                    default: return nil
                    }
                case .angle:
                    guard count == 1, case .point(let x, let y) = v[0] else { return nil }
                    return .number(Bingo.direction(x, y))
                case .unit:
                    guard count == 1 else { return nil }
                    switch v[0] {
                    case .point(let x, let y): let u = Bingo.unit2(x, y); return .point(u.x, u.y)
                    case .point3(let x, let y, let z): let u = Bingo.unit3(x, y, z); return .point3(u.x, u.y, u.z)
                    default: return nil
                    }
                }
            }
        }

        /// The reader a formula with no reader is given: never called, since such a formula reads no other thing.
        static let noRead: (Read) throws -> Value = { _ in throw Failure(offset: 0, expected: "no reader") }

        /// What a row is kept under in a pass's memo.
        struct RowKey: Hashable {
            let compiled: ObjectIdentifier
            let use: Int
            let strict: Bool
        }
    }
}

extension Bingo.Compiled.Link {
    /// The formula `kept` worked out flat in a frame: its value exactly as the tree gives it, or nil where it yields
    /// and is worked out on the tree.
    func run(_ kept: Bingo.Kept, t: Double, pose: Bingo.Value, place: Bingo.Value?, strict: Bool, use: Int,
             param: ((Bingo.Symbol) throws -> Bingo.Value)?) -> Bingo.Value? {
        let memo = FrameLetMemo.current
        let row: Bingo.Compiled.Row
        if let memo {
            let key = Bingo.Compiled.RowKey(compiled: ObjectIdentifier(compiled), use: use, strict: strict)
            if let known = memo.flatRows[key] {
                row = known
            } else {
                row = Bingo.Compiled.Row(compiled)
                memo.flatRows[key] = row
            }
        } else {
            row = Bingo.Compiled.Row(compiled)
        }
        let frame = Bingo.Compiled.Frame(t: t, pose: pose, place: place, strict: strict, use: use, param: param, memo: memo)
        return row.run(routine, kept, frame)
    }
}

extension Bingo.Compiled {
    /// Whether `routine`, or a `let` it reads, itself or through the `let`s and `fn`s it reaches, holds a `tree`
    /// instruction.
    func reachesTree(_ routine: Routine) -> Bool {
        var seen = Set<Int>()
        func reaches(_ r: Routine) -> Bool {
            if r.holdsTree { return true }
            for n in r.lets where seen.insert(n).inserted {
                if let l = letRoutines[n], reaches(l) { return true }
            }
            return false
        }
        return reaches(routine)
    }
}

extension Scene {
    /// How many `frame` formulas of the scene's things run flat with no `tree` instruction they reach, how many reach
    /// one, and how many have no routine and are worked out on the tree: a count a test reads.
    func flatTally() -> (flat: Int, partial: Int, tree: Int) {
        var flat = 0, partial = 0, tree = 0
        for a in actors + groups {
            for chain in a.frame.values {
                for kept in chain {
                    guard let link = kept.flat else { tree += 1; continue }
                    if link.compiled.reachesTree(link.routine) { partial += 1 } else { flat += 1 }
                }
            }
        }
        return (flat, partial, tree)
    }
}
