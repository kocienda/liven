import Foundation
import LivenEngine
import Synchronization

/// The token every scope holding one `kept` table carries (`Bingo.Scope.keptToken`), made with the table by
/// `keepingLets()` and dropped with it. The scopes that share one read the same program, beats, frame, lists, light and
/// kept values, so their formulas share one flat program, which the token makes the first time it is asked and holds.
final class KeptToken: @unchecked Sendable {
    private let lock = NSLock()
    private var made: Bingo.Compiled?
    /// The `fn`s whose calls with numbers are kept (`Program.keepableFunctions`), and the answers kept so far.
    let fns: Set<Bingo.Symbol>
    let answers = Answers()

    /// One call of a kept `fn`: its name and the numbers it was given.
    struct Call: Hashable {
        let fn: Bingo.Symbol
        let numbers: [Double]
    }

    /// The bytes of answers a token keeps, counted by `Answers.bytes(of:_:)`: past it the least recently used are
    /// dropped, down to three quarters of it, and worked out again where they are next asked.
    static let callsBudget = 64 << 20

    /// `fns` by number, which the tree's `call` asks at every call (`Bingo.SymbolMap`).
    let fnLookup: Bingo.SymbolMap<Bool>

    init(fns: Set<Bingo.Symbol> = []) {
        self.fns = fns
        var lookup = Bingo.SymbolMap<Bool>(minimumCapacity: fns.count)
        for f in fns { lookup[f] = true }
        fnLookup = lookup
    }

    /// The answers of the kept `fn`s' calls, shared by the tree and the flat program, held apart from the token so
    /// that the program it makes holds no token.
    final class Answers: @unchecked Sendable {
        /// Each kept answer with the tick it was last kept or read at, by which the least recently used go first.
        private var calls: [Call: (value: Bingo.Value, used: UInt64)] = [:]
        private var tick: UInt64 = 0
        /// The bytes kept, as `bytes(of:_:)` counts them, and the most they may come to.
        private var kept = 0
        let budget: Int
        private var callLock = os_unfair_lock()

        init(budget: Int = KeptToken.callsBudget) { self.budget = budget }

        /// The kept answer of `call`, if it was worked out before.
        func answer(_ call: Call) -> Bingo.Value? {
            os_unfair_lock_lock(&callLock)
            defer { os_unfair_lock_unlock(&callLock) }
            guard let i = calls.index(forKey: call) else { return nil }
            tick &+= 1
            calls.values[i].used = tick
            return calls.values[i].value
        }

        /// Keeps `value` as the answer of `call`, dropping the least recently used answers once the bytes kept pass
        /// the budget.
        func keep(_ value: Bingo.Value, for call: Call) {
            os_unfair_lock_lock(&callLock)
            defer { os_unfair_lock_unlock(&callLock) }
            tick &+= 1
            if let old = calls.updateValue((value, tick), forKey: call) { kept -= Self.bytes(of: call, old.value) }
            kept += Self.bytes(of: call, value)
            if kept > budget { drop() }
        }

        /// How many answers are kept.
        var count: Int {
            os_unfair_lock_lock(&callLock)
            defer { os_unfair_lock_unlock(&callLock) }
            return calls.count
        }

        /// The bytes the kept answers come to, as `bytes(of:_:)` counts them.
        var bytes: Int {
            os_unfair_lock_lock(&callLock)
            defer { os_unfair_lock_unlock(&callLock) }
            return kept
        }

        /// The least recently used answers dropped until the bytes kept are three quarters of the budget, the lock held.
        private func drop() {
            let goal = budget / 4 * 3
            for (call, entry) in calls.sorted(by: { $0.value.used < $1.value.used }) {
                guard kept > goal else { break }
                calls.removeValue(forKey: call)
                kept -= Self.bytes(of: call, entry.value)
            }
        }

        /// What one kept answer is counted as: its call's numbers, its value and a table entry's own room.
        static func bytes(of call: Call, _ value: Bingo.Value) -> Int {
            64 + call.numbers.count * 8 + MemoryLayout<(Bingo.Value, UInt64)>.stride + Self.held(value)
        }

        /// The bytes a value holds outside itself: a list's items, a word's letters.
        private static func held(_ value: Bingo.Value) -> Int {
            switch value {
            case .list(let parts): return parts.count * Bingo.List.width(of: parts.first ?? .number(0))
            case .word(let s): return s.utf8.count
            default: return 0
            }
        }
    }

    /// The kept answer of `call`, if it was worked out before.
    func answer(_ call: Call) -> Bingo.Value? { answers.answer(call) }

    /// Keeps `value` as the answer of `call`.
    func keep(_ value: Bingo.Value, for call: Call) { answers.keep(value, for: call) }

    /// The flat program of the scopes that carry this token, made from `scope`, one of them, the first time.
    func compiled(_ scope: Bingo.Scope) -> Bingo.Compiled {
        lock.lock()
        defer { lock.unlock() }
        if let made { return made }
        let c = Bingo.Compiled(scope: scope, fns: fns, answers: answers)
        made = c
        return c
    }

    /// The flat program made before the kept values, from `scope`, which holds none of them: `keepingLets()` works
    /// each kept `let` out through it and seals it before the token is carried by any other scope.
    func compiling(_ scope: Bingo.Scope) -> Bingo.Compiled {
        lock.lock()
        defer { lock.unlock() }
        let c = Bingo.Compiled(scope: scope, fns: fns, answers: answers, keeping: true)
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
    /// What the scopes share is read once from the first and folded in: the beats, `pi`, the frame's size and the
    /// light. A kept `let`'s value is read from the program's table of them when a routine runs, so the program can
    /// be made before the kept values and work each of them out (`Scope.keepingLets()`). What differs between the
    /// scopes, `i` and `n`, a moving param and what a frame gives, is read when a routine runs too.
    final class Compiled: @unchecked Sendable {
        /// An instruction. Registers are numbered from the routine's window; an index into one of the routine's tables
        /// names a constant, a callee, an expression, a function, a symbol, a list of registers, a curve or a text.
        enum Op {
            case constant(Int, Int)
            case time(Int)
            case pose(Int)
            case place(Int)
            /// `travel`, the travel of the use on a route the thing is in, which the frame carries read.
            case travel(Int)
            /// A number of the thing the formula is on, fixed for the movie, which the frame carries read: `jaunt()`
            /// at 0 and `material('key')` at 1 and on, in `Material.keys`' order (`Own`).
            case own(Int, Int)
            /// A reader's call with every argument written, declared when the routine is made (`Compiled.reads`) and
            /// read off the scene before the run, which the frame carries filled: the `k`th of the program's reads.
            case declared(Int, Int)
            /// `route_at(d)` or `route_heading(d)` where `d` is worked out: the route the `k`th of the program's reads
            /// resolves (`Compiled.routeRead`), read off the scene before the run, at the register's distance; a
            /// heading where true.
            case route(Int, Int, Int, Bool)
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
            /// A call of a `fn` whose answers are kept by its numbers (`KeptToken.Call`): as `call`, then its symbol.
            case keptCall(Int, Int, Int, Int, Int)
            case ease(Int, Int, Int)
            case format(Int, Int, Int)
            /// `item(list, k)` of a list fixed for the program: the register, the list among the routine's, and `k`.
            case item(Int, Int, Int)
            /// A `sum`'s or a `list`'s count, refused unless a whole number of 0 or more (`Bingo.totalLimit`).
            case loopCount(Int)
            /// The index set to 0 and its first stretch begun: the index, the limit, the stretch's start, the count.
            case loopStart(Int, Int, Int, Int)
            /// Jump to the instruction when the index has reached the count: the index, the limit, the stretch's start,
            /// the count, the target. Each turn compares the index with the limit alone, the lesser of the count and the
            /// turns left before the load's stop is read (`Row.untilStop`), so the stop costs a turn nothing.
            case loopTest(Int, Int, Int, Int, Int)
            /// The index one more, and back to its test.
            case loopNext(Int, Int)
            /// A `sum`'s running total: started empty, a term added, and its value at the end.
            case sumStart(Int)
            case sumAdd(Int, Int)
            case sumEnd(Int)
            /// A `list`'s values: started empty for the count, a value kept, and its value at the end.
            case gatherStart(Int, Int)
            case gatherAdd(Int, Int)
            case gatherEnd(Int)
            /// An expression worked out on the tree, at a formula's or a `let`'s own level, where no `fn`'s
            /// parameter is bound.
            case tree(Int, Int)
            case yield
            case finite(Int)
        }

        typealias Arith = Bingo.Arith
        typealias Comparison = Bingo.Comparison

        /// The numbers of the thing a formula is on that are fixed for the movie, as `Op.own` reads them: its jaunt,
        /// then its material's numbers in `Material.keys`' order, each as the tree's `jaunt()` and `material('key')`
        /// give it (`Scene.ownNumbers`).
        struct Own {
            let jaunt: Double
            let material: (Double, Double, Double, Double, Double)

            subscript(k: Int) -> Double {
                switch k {
                case 0: jaunt
                case 1: material.0
                case 2: material.1
                case 3: material.2
                case 4: material.3
                default: material.4
                }
            }
        }

        /// The built-ins called on their numeric bodies (`Bingo.polarPoint` and the rest).
        enum Native {
            case sin, cos, abs, round, floor, ceil, fract, sqrt, exp, sign, min, max, clamp, remap, pulse, polar, turn
            case mix, len, x, y, z, rotx, roty, rotz, project, smooth, pow, mod, dist, dot, angle, unit
            case gauss, superellipse, cross

            static let byName: [String: Native] = [
                "sin": .sin, "cos": .cos, "abs": .abs, "round": .round, "floor": .floor, "ceil": .ceil, "fract": .fract,
                "sqrt": .sqrt, "exp": .exp, "sign": .sign, "min": .min, "max": .max, "clamp": .clamp, "remap": .remap,
                "pulse": .pulse, "polar": .polar, "turn": .turn, "mix": .mix, "len": .len, "x": .x, "y": .y, "z": .z,
                "rotx": .rotx, "roty": .roty, "rotz": .rotz, "project": .project, "smooth": .smooth, "pow": .pow,
                "mod": .mod, "dist": .dist, "dot": .dot, "angle": .angle, "unit": .unit,
                "gauss": .gauss, "superellipse": .superellipse, "cross": .cross,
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
            /// The lists `item` reads, each its values.
            let items: [[Value]]
            /// A `fn`'s number among the program's, for the mark that it is being worked out; -1 for any other.
            let fn: Int
            /// Whether it holds a `tree` instruction itself, or a `fn` it calls does.
            let holdsTree: Bool
            /// The `let`s it reads, itself and through the `fn`s it calls.
            let lets: Set<Int>
            /// The program's reads it declares, itself and through the `fn`s it calls (`Op.declared`).
            let reads: Set<Int>
            /// A `fn`'s name, by which its bare forms are made (`Compiled.bare`); nil for any other routine.
            let symbol: Symbol?
            /// Its bare forms asked for so far, by the kinds of the values it was called with: the form, or nil
            /// where there is none, and the count of kept values the answer was made at where more may change it.
            var bareKnown: [(signature: UInt64, bare: Bare?, epoch: Int)] = []
            var bareLock = os_unfair_lock()
            /// The first answer of `bareKnown` settled for good, its signature and form written once before `settled`
            /// is set and never again, so a call that finds it reads it with no lock: every worker of a sweep asks the
            /// same routine for the same form, and the lock taken at each call was a line they all fought over.
            @exclusivity(unchecked) private(set) var settledSignature: UInt64 = 0
            @exclusivity(unchecked) private(set) var settledBare: Bare?
            let settled = Atomic<Bool>(false)

            /// The form settled for good for `signature`, read with no lock; nil where none is settled for it yet,
            /// and the caller asks `bareKnown` under the lock.
            func settledForm(_ signature: UInt64) -> Bare?? {
                guard settled.load(ordering: .acquiring), settledSignature == signature else { return nil }
                return .some(settledBare)
            }

            /// Records `bare` as the form for `signature`, under `bareLock`, and the first one settled for good as
            /// the lock-free answer.
            func record(_ signature: UInt64, _ bare: Bare?, epoch: Int) {
                os_unfair_lock_lock(&bareLock)
                bareKnown.removeAll { $0.signature == signature }
                bareKnown.append((signature, bare, epoch))
                if epoch < 0, !settled.load(ordering: .relaxed) {
                    settledSignature = signature
                    settledBare = bare
                    settled.store(true, ordering: .releasing)
                }
                os_unfair_lock_unlock(&bareLock)
            }

            init(_ b: Builder, result: Int, fn: Int, symbol: Symbol? = nil) {
                self.symbol = symbol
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
                items = b.items
                self.fn = fn
                holdsTree = b.holdsTree || b.callees.contains { $0.holdsTree }
                lets = b.callees.reduce(into: b.lets) { $0.formUnion($1.lets) }
                reads = b.callees.reduce(into: b.reads) { $0.formUnion($1.reads) }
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
            var items: [[Value]] = []
            var holdsTree = false
            var lets: Set<Int> = []
            var reads: Set<Int> = []
            /// The register each `sum`'s or `list`'s index is bound to, by its slot, while its body is compiled.
            var slots: [Int: Int] = [:]
            /// How many `sum`s and `list`s the expression being compiled is inside: inside one, nothing is worked
            /// out on the tree, which would not see the index.
            var loops = 0

            mutating func register() -> Int {
                width += 1
                return width - 1
            }

            struct Mark {
                let code, constants, callees, expressions, functions, symbols, lists, curves, texts, items: Int
                let holdsTree: Bool
                let lets: Set<Int>
                let reads: Set<Int>
            }

            var mark: Mark {
                Mark(code: code.count, constants: constants.count, callees: callees.count, expressions: expressions.count,
                     functions: functions.count, symbols: symbols.count, lists: lists.count, curves: curves.count,
                     texts: texts.count, items: items.count, holdsTree: holdsTree, lets: lets, reads: reads)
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
                items.removeLast(items.count - m.items)
                holdsTree = m.holdsTree
                lets = m.lets
                reads = m.reads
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
            /// The program's reads the routine reaches, itself and through the `let`s and `fn`s it reads, each with its
            /// number, which the sweep reads off the scene before the run (`Op.declared`); and one past the largest
            /// number, the room a frame's filled reads take.
            var reads: [(number: Int, read: Read)] = []
            var span = 0
        }

        let program: Program
        /// The value of each kept `let` by its number, nil for a `let` that is not kept: written while the kept
        /// values are worked out, before the program is shared, and only read after.
        let keptValues: UnsafeMutablePointer<Value?>
        /// How many kept `let`s were worked out flat (`work`): a count a test reads.
        private(set) var flatLets = 0
        /// How many grids were sampled whole by a `fn`'s flat routine (`sample`): a count a test reads.
        private(set) var flatGrids = 0
        let beats: SymbolMap<Double>
        let frame: (w: Double, h: Double)?
        let lightValues: [Reserved: Value]
        let listNames: Set<String>
        /// The `fn`s whose calls with numbers are kept, and the token's table of their answers, which the tree shares.
        let keptFns: Set<Symbol>
        private let answers: KeptToken.Answers?
        /// The scope the program was made from, held with no frame, no copy and no `missing`, where a list argument is
        /// resolved as the tree resolves one (`Context.list`): nil where the scope has no lists, and none resolves.
        private var listHeld: Context.Held?
        /// The token the `let`s kept for a moment are kept under in a pass (`FrameLetMemo`), as the tree keeps them.
        let frameLets: FrameLets?
        /// Every `let` by number: its symbol, whether it is kept for a moment, and its routine, nil for a kept one.
        let letSymbols: [Symbol]
        let letMoment: [Bool]
        private(set) var letRoutines: [Routine?] = []
        let letNumbers: [Symbol: Int]
        let lock = NSLock()
        /// The bare forms of the file's `fn`s (`BingoBare.swift`), read and written under `lock`.
        var bares = BareTable()
        /// Whether a routine of the program reads a number of the thing its formula is on (`Op.own`), so a frame
        /// of it carries them; set under `lock` as the routine is made, before a frame of it runs.
        private(set) var readsOwn = false
        /// Every reader's call declared by a routine of the program (`declare`), each read made once however many
        /// routines make it, by its number; appended under `lock` as a routine is made, and copied into each `Link`.
        private(set) var reads: [Read] = []
        private var readNumbers: [Read: Int] = [:]
        private var fnRoutines: [Symbol: Routine?] = [:]
        private var fnBusy: Set<Symbol> = []
        private var fnCount = 0
        private var formulas: [ObjectIdentifier: Routine?] = [:]
        /// The routines of the loops met on the tree walk (`loopRoutine`), nil for one that cannot be flat.
        private var loopRoutines: [LoopKey: Routine?] = [:]
        /// Whether a `let` is compiled when a routine first reads it (`init(reached:)`), and those being compiled.
        private let lazyLets: Bool
        private var letsCompiling: Set<Int> = []
        /// The rows a formula worked out where the file is read takes and gives back, one a thread at once.
        private var rows: [Row] = []
        private var rowsLock = os_unfair_lock()

        /// `keeping` where the program is made before the kept values (`KeptToken.compiling`): its table starts
        /// empty and no `let` is compiled until `work`, `keep` and `seal` have filled it.
        /// `reached` where it is made for one evaluation's loops (`Context.Held.loops`): a `let` is compiled when a
        /// routine first reads it, not all of them when it is made.
        init(scope: Scope, fns: Set<Symbol> = [], answers: KeptToken.Answers? = nil, keeping: Bool = false, reached: Bool = false) {
            lazyLets = reached
            program = scope.program
            keptFns = answers == nil ? [] : fns
            self.answers = answers
            beats = scope.beatIndex
            frame = scope.frame
            var light: [Reserved: Value] = [:]
            for r in [Reserved.lightFrom, .lightAmount, .lightSky, .lightShine] { light[r] = scope.lightValue(r) }
            lightValues = light
            listNames = Set(scope.lists.keys)
            if scope.lists.isEmpty {
                listHeld = nil
            } else {
                var bare = scope
                bare.now = nil
                bare.each = nil
                bare.missing = nil
                listHeld = Context.Held(bare)
            }
            frameLets = scope.frameLets
            let symbols = scope.program.lets.keys.sorted().map { Symbol($0) }
            letSymbols = symbols
            letNumbers = Dictionary(uniqueKeysWithValues: symbols.enumerated().map { ($1, $0) })
            letMoment = symbols.map { scope.frameLets?.names.contains($0) ?? false }
            keptValues = .allocate(capacity: Swift.max(symbols.count, 1))
            keptValues.initialize(repeating: nil, count: Swift.max(symbols.count, 1))
            letRoutines = Array(repeating: nil, count: symbols.count)
            guard !keeping else {
                bares.sealed = false
                return
            }
            for (n, s) in symbols.enumerated() { keptValues[n] = scope.kept[s] }
            if !reached { compileLets() }
        }

        deinit {
            keptValues.deinitialize(count: Swift.max(letSymbols.count, 1))
            keptValues.deallocate()
        }

        /// The routine of every `let` that is not kept and has none yet.
        private func compileLets() {
            for (n, s) in letSymbols.enumerated() where keptValues[n] == nil && letRoutines[n] == nil {
                guard let l = program.letIndex[s] else { continue }
                var b = Builder()
                let r = operand(l.body, &b, params: nil)!
                letRoutines[n] = Routine(b, result: r, fn: -1)
            }
        }

        /// The `let` `s`, one that may be kept, worked out flat in `held`'s scope, which holds the kept values worked
        /// out so far and no frame: its value exactly as the tree gives it, or nil where it yields, and the caller
        /// works it out on the tree. No call is kept by its arguments, as the tree keeps none here.
        func work(_ s: Symbol, _ held: Context.Held) -> Value? {
            guard let n = letNumbers[s] else { return nil }
            lock.lock()
            routineOf(n, held)
            guard let routine = letRoutines[n] else {
                lock.unlock()
                return nil
            }
            lock.unlock()
            // A `let` on the tree whole gains nothing flat.
            if routine.code.count == 1, case .tree = routine.code[0] { return nil }
            guard let v = run(routine, LoadHost(held: held, answers: false)) else { return nil }
            // Counted under the lock: the `let`s of one wave are worked out at once (`Scope.keepingLets`).
            lock.lock()
            flatLets += 1
            lock.unlock()
            return v
        }

        /// Gives each of `names`, kept `let`s worked out next and at once on several threads (`Scope.keepingLets`),
        /// its routine now, in `held`'s scope, so that no routine is made while another thread runs one: a run reads
        /// the routines with no lock.
        func prepare(_ names: [Symbol], _ held: Context.Held) {
            lock.lock()
            defer { lock.unlock() }
            for s in names { if let n = letNumbers[s] { routineOf(n, held) } }
        }

        /// Makes `let` `n`'s routine where it has none, its list calls resolved in `held`'s scope; called under `lock`.
        private func routineOf(_ n: Int, _ held: Context.Held) {
            guard letRoutines[n] == nil, let l = program.letIndex[letSymbols[n]] else { return }
            if listHeld != nil { listHeld = held }
            var b = Builder()
            let r = operand(l.body, &b, params: nil)!
            letRoutines[n] = Routine(b, result: r, fn: -1)
        }

        /// Keeps `value` as the kept `let` `s`'s, read from here on by every routine that reads the `let`.
        func keep(_ value: Value, for s: Symbol) {
            guard let n = letNumbers[s] else { return }
            keptValues[n] = value
            letRoutines[n] = nil
            bares.kept()
        }

        /// Ends the working out of the kept values: `held`'s scope holds them all, and every `let` that is not kept
        /// is given its routine.
        func seal(_ held: Context.Held) {
            lock.lock()
            defer { lock.unlock() }
            if listHeld != nil { listHeld = held }
            compileLets()
            bares.sealed = true
        }

        /// The link of `kept`'s formula, compiled the first time it is asked; nil where the formula is worked out on
        /// the tree: it reads another moment, or its scope carries no token. A behavior's `during` window is no bar:
        /// the chain hands the routine the time held to it, as it hands the tree; nor is a reader's call, which is
        /// declared and read before the run where its arguments are written (`declare`).
        static func link(for kept: Kept) -> Link? {
            guard let token = kept.scope.keptToken, !kept.readsMoment else { return nil }
            let c = token.compiled(kept.scope)
            guard let routine = c.routine(for: kept.expression) else { return nil }
            // A formula that calls a reader the routine could not declare works it out on the tree with no reader, which
            // fails every time, so the formula is the tree's whole.
            if kept.callsReaders, c.reachesTree(routine) { return nil }
            var link = Link(compiled: c, routine: routine)
            let numbers = c.readsReached(routine)
            if !numbers.isEmpty {
                c.lock.lock()
                link.reads = numbers.sorted().map { ($0, c.reads[$0]) }
                c.lock.unlock()
                link.span = (numbers.max() ?? -1) + 1
            }
            return link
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

        /// `e`, a formula of this program written in a file, worked out flat where the file is read, in `held`'s
        /// scope, which has no frame: its value exactly as the tree gives it, or nil where it yields or is worked out
        /// on the tree whole, and the caller works it out on the tree.
        func load(_ e: Expression, _ held: Context.Held) -> Value? {
            guard let routine = routine(for: e) else { return nil }
            // A formula on the tree whole gains nothing flat.
            if routine.code.count == 1, case .tree = routine.code[0] { return nil }
            return run(routine, LoadHost(held: held))
        }

        /// `routine` run where the file is read, on a row taken for the run and given back.
        private func run(_ routine: Routine, _ host: LoadHost) -> Value? {
            os_unfair_lock_lock(&rowsLock)
            let row = rows.popLast() ?? Row(self)
            os_unfair_lock_unlock(&rowsLock)
            let frame = Frame(t: 0, pose: .number(0), place: nil, strict: false, use: -1, param: nil, memo: nil, atLoad: true)
            let value: Value?
            if BingoProfile.on {
                let profile = BingoProfile.local()
                let calls = row.calls
                let answered = row.answered
                let started = profile.enter(BingoProfile.flat)
                value = row.run(routine, host, frame)
                profile.leave(BingoProfile.flat, fn: false, started)
                profile.add(BingoProfile.flatCalls, calls: row.calls - calls, kept: row.answered - answered)
            } else {
                value = row.run(routine, host, frame)
            }
            os_unfair_lock_lock(&rowsLock)
            rows.append(row)
            os_unfair_lock_unlock(&rowsLock)
            return value
        }

        /// A `sum`'s or a `list`'s body met on the tree walk (`Context.total`, `gathered`), the loop's index at `slot`
        /// and the `locals` slots below it bound where it is met: the routine of the loop alone, those locals its first
        /// registers and the count the one after, compiled the first time it is asked and kept by the body. Nil where
        /// the body cannot be flat, or reads what the tree gives only in a frame (`t`, `pose`, `place`, a moving
        /// param), which a routine run where the file is read yields on every time.
        func loopRoutine(slot: Int, body: Expression, gather: Bool, locals: Int) -> Routine? {
            lock.lock()
            defer { lock.unlock() }
            let key = LoopKey(body: ObjectIdentifier(body), slot: slot, locals: locals, gather: gather)
            if let known = loopRoutines[key] { return known }
            var b = Builder()
            b.width = locals + 1
            var made: Routine?
            if let r = loop(slot, counted: locals, body, gather: gather, &b, params: locals), !b.code.contains(where: Compiled.framed) {
                // The routine holds the body, so its identifier is given to no other while it is kept.
                b.expressions.append(body)
                made = Routine(b, result: r, fn: -1)
            }
            loopRoutines[key] = made
            return made
        }

        /// What a loop met on the tree is kept by: its body, where its index is bound and whether it gathers.
        struct LoopKey: Hashable {
            let body: ObjectIdentifier
            let slot, locals: Int
            let gather: Bool
        }

        /// Whether `op` reads what only a frame gives.
        private static func framed(_ op: Op) -> Bool {
            switch op {
            case .time, .pose, .place, .param, .declared, .route: return true
            default: return false
            }
        }

        /// `routine`, a loop's (`loopRoutine`), run where the file is read with `locals` in its first registers and
        /// `count`, already held to a whole number of 0 or more, after them: the loop's value exactly as the tree gives
        /// it, or nil where it yields, a local is unbound or the load is stopped, and the tree works the loop out.
        func runLoop(_ routine: Routine, slot: Int, body: Expression, gather: Bool, _ locals: ArraySlice<Value?>, count: Double, _ held: Context.Held, now: UnsafePointer<Now?>? = nil, lenient: Bool = false) -> Value? {
            os_unfair_lock_lock(&rowsLock)
            let row = rows.popLast() ?? Row(self)
            os_unfair_lock_unlock(&rowsLock)
            defer {
                os_unfair_lock_lock(&rowsLock)
                rows.append(row)
                os_unfair_lock_unlock(&rowsLock)
            }
            let frame = Frame(t: 0, pose: .number(0), place: nil, strict: false, use: -1, param: nil, memo: nil, atLoad: true)
            return row.run(loop: routine, slot: slot, body: body, gather: gather, locals, count: count, LoadHost(held: held, now: now, lenient: lenient), frame)
        }

        /// The file's `fn` `s`, one of two numbers, run flat at each place of a grid, `around` places round each of
        /// `rows` rings, row by row, in `held`'s scope, which has no frame: `s(c / around, r / (rows - 1))`, each
        /// value handed to `take` exactly as the tree gives it. Nil where every place was taken; else the first
        /// place that was not: the `fn` has no flat routine (ring 0, place 0), its run yields there, or `take`
        /// gives false. The caller then works the whole grid out on the tree, which gives the values or the
        /// refusal in today's words; every place before the one named gives on the tree what it gave here.
        func sample(_ s: Symbol, around: Int, rows: Int, _ held: Context.Held, _ take: (Value) -> Bool) -> (ring: Int, round: Int)? {
            lock.lock()
            let routine = program.functionIndex[s].flatMap { $0.params.count == 2 ? fnRoutine(s) : nil }
            lock.unlock()
            guard let routine, rows > 1, around > 0 else { return (0, 0) }
            os_unfair_lock_lock(&rowsLock)
            let row = self.rows.popLast() ?? Row(self)
            os_unfair_lock_unlock(&rowsLock)
            defer {
                os_unfair_lock_lock(&rowsLock)
                self.rows.append(row)
                os_unfair_lock_unlock(&rowsLock)
            }
            let frame = Frame(t: 0, pose: .number(0), place: nil, strict: false, use: -1, param: nil, memo: nil, atLoad: true)
            let host = LoadHost(held: held)
            let profile = BingoProfile.on ? BingoProfile.local() : nil
            let calls = row.calls, answered = row.answered
            let started = profile?.enter(BingoProfile.flat) ?? 0
            defer {
                profile?.leave(BingoProfile.flat, fn: false, started)
                profile?.add(BingoProfile.flatCalls, calls: row.calls - calls, kept: row.answered - answered)
            }
            for r in 0 ..< rows {
                // A stopped load hands the grid to the tree, which throws its stop.
                if LoadStop.stopping { return (r, 0) }
                let along = Double(r) / (Double(rows) - 1)
                for c in 0 ..< around {
                    guard let v = row.run(fn: routine, Double(c) / Double(around), along, host, frame), take(v) else { return (r, c) }
                }
            }
            lock.lock()
            flatGrids += 1
            lock.unlock()
            return nil
        }

        // MARK: - Compiling

        /// `e` compiled at a formula's or a `let`'s own level (`params` nil), where what cannot be flat is worked out on
        /// the tree, or in a `fn`'s body of `params` parameters, where it leaves the `fn` on the tree: the register
        /// that holds its value.
        private func operand(_ e: Expression, _ b: inout Builder, params: Int?) -> Int? {
            guard params == nil, b.loops == 0 else { return compile(e, &b, params: params) }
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
            // Nested past what the stack holds: the tree takes it, and refuses it in words.
            if Cores.stackLow() { return nil }
            switch e.kind {
            case .number(let d):
                return b.constant(.number(d))
            case .quoted(let s):
                return b.constant(.word(s))
            case .name(let s):
                return name(s, &b)
            case .local(let slot, _):
                // A `sum`'s or a `list`'s index is the register its loop binds; a `fn`'s parameter is its own.
                if let r = b.slots[slot] { return r }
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
            case .chain(let first, let links):
                guard var a = operand(first, &b, params: params) else { return nil }
                for l in links {
                    guard let c = operand(l.operand, &b, params: params) else { return nil }
                    let to = b.register()
                    b.code.append(.binary(to, l.op, a, c))
                    a = to
                }
                return a
            case .compare(let op, let x, let y):
                guard let a = operand(x, &b, params: params), let c = operand(y, &b, params: params) else { return nil }
                let to = b.register()
                b.code.append(.compare(to, op, a, c))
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
                return call(callee, args, &b, params: params, at: e.offset)
            case .total(_, let slot, let count, let body):
                return loop(slot, count, body, gather: false, &b, params: params)
            case .gather(_, let slot, let count, let body):
                return loop(slot, count, body, gather: true, &b, params: params)
            case .moment:
                return nil
            }
        }

        /// `sum(k, count, body)` or `list(k, count, body)`, as `Context.total` and `gathered` work it out: the count
        /// once, then the body with `k` bound from 0, its values added or kept in order. The body is compiled with
        /// nothing on the tree, so a body that cannot be flat leaves the whole loop to the tree.
        private func loop(_ slot: Int, _ count: Expression, _ body: Expression, gather: Bool, _ b: inout Builder, params: Int?) -> Int? {
            guard let c = operand(count, &b, params: params) else { return nil }
            return loop(slot, counted: c, body, gather: gather, &b, params: params)
        }

        /// The loop of `loop`, its count already in register `c`.
        private func loop(_ slot: Int, counted c: Int, _ body: Expression, gather: Bool, _ b: inout Builder, params: Int?) -> Int? {
            let k = b.register(), acc = b.register(), limit = b.register(), stretch = b.register()
            b.code.append(.loopCount(c))
            b.code.append(gather ? .gatherStart(acc, c) : .sumStart(acc))
            b.code.append(.loopStart(k, limit, stretch, c))
            let test = b.code.count
            b.code.append(.yield)
            let outer = b.slots[slot]
            b.slots[slot] = k
            b.loops += 1
            let r = operand(body, &b, params: params)
            b.loops -= 1
            b.slots[slot] = outer
            guard let r else { return nil }
            b.code.append(gather ? .gatherAdd(acc, r) : .sumAdd(acc, r))
            b.code.append(.loopNext(k, test))
            b.code[test] = .loopTest(k, limit, stretch, c, b.code.count)
            b.code.append(gather ? .gatherEnd(acc) : .sumEnd(acc))
            return acc
        }

        /// A free name, read in `Context.name`'s order: a list's name, which is refused; a moving param; a `let`, kept or
        /// worked out; a beat; the thing's place; and anything else, a beat a host did not give or an unknown name, on
        /// the tree.
        private func name(_ s: Symbol, _ b: inout Builder) -> Int {
            if listNames.contains(s.text), program.letIndex[s] == nil { return b.yielding() }
            if s.hole {
                let to = b.register()
                b.symbols.append(s)
                b.code.append(.param(to, b.symbols.count - 1))
                return to
            }
            if let n = letNumbers[s] {
                if lazyLets, keptValues[n] == nil, letRoutines[n] == nil { compileLet(n) }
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
            // The use's travel, read after the file's own names, the beats and `place`, as `Context.name` reads it.
            if s == .travel {
                let to = b.register()
                b.code.append(.travel(to))
                return to
            }
            return b.yielding()
        }

        /// `let` `n`'s routine, made where a routine first reads it, under `lock`; a `let` met again while its own
        /// routine is made gets none, and a read of it yields to the tree, which refuses the loop in its words.
        private func compileLet(_ n: Int) {
            guard !letsCompiling.contains(n), let l = program.letIndex[letSymbols[n]] else { return }
            letsCompiling.insert(n)
            defer { letsCompiling.remove(n) }
            var b = Builder()
            let r = operand(l.body, &b, params: nil)!
            letRoutines[n] = Routine(b, result: r, fn: -1)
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

        /// A call, as `Context.call` makes it: a reader with every argument written is declared and read before the
        /// run (`declare`), and any other is on the tree; a file's own `fn` is its routine; `ease` and `format` with
        /// their quoted names; a built-in on its numeric body where it has one and else boxed; the list functions,
        /// `sum` and `shot_length` on the tree.
        private func call(_ callee: Callee, _ args: [Expression], _ b: inout Builder, params: Int?, at offset: Int) -> Int? {
            // A reader and a joint's reader are no `fn`'s to replace, as `Context.call` asks them first.
            switch callee.kind {
            case .reader, .joint: return declare(callee, args, &b, at: offset)
            default: break
            }
            if let fn = program.functionIndex[callee.symbol] {
                guard args.count == fn.params.count else { return b.yielding() }
                guard let routine = fnRoutine(callee.symbol) else { return nil }
                guard let from = values(args, &b, params: params) else { return nil }
                let to = b.register()
                b.callees.append(routine)
                if keptFns.contains(callee.symbol) {
                    b.symbols.append(callee.symbol)
                    b.code.append(.keptCall(to, b.callees.count - 1, from, args.count, b.symbols.count - 1))
                } else {
                    b.code.append(.call(to, b.callees.count - 1, from, args.count))
                }
                b.code.append(.finite(to))
                return to
            }
            switch callee.kind {
            case .list:
                return listCall(callee.name, args, &b, params: params)
            case .jaunt where args.isEmpty:
                // The thing's own jaunt, as `Context.jaunt` reads it with no name.
                return own(0, &b)
            case .material where args.count == 1:
                // The thing's own material's number under a key written in quotes, as `Context.material` reads it.
                guard case .quoted(let key) = args[0].kind, let k = Material.keys.firstIndex(of: key) else { return nil }
                return own(k + 1, &b)
            case .route:
                return routeCall(callee, args, &b, params: params, at: offset)
            case .reader, .outline, .pair, .vel, .material, .jaunt, .hang, .joint:
                return declare(callee, args, &b, at: offset)
            case .sum, .shotLength, .tripTime:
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

        /// `read`'s number among the program's reads, made the next where it is new.
        private func number(_ read: Read) -> Int {
            if let known = readNumbers[read] { return known }
            reads.append(read)
            readNumbers[read] = reads.count - 1
            return reads.count - 1
        }

        /// A reader's call declared for the run: the read it makes, numbered among the program's reads, and an
        /// instruction that takes its value from what the frame filled before the run. Nil, and the formula worked
        /// out on the tree, where an argument is not written as the read takes it, which the tree refuses in its
        /// words, or is worked out, which only the run would know.
        private func declare(_ callee: Callee, _ args: [Expression], _ b: inout Builder, at offset: Int) -> Int? {
            guard let read = Compiled.declaredRead(callee, args, at: offset) else { return nil }
            let k = number(read)
            b.reads.insert(k)
            let to = b.register()
            b.code.append(.declared(to, k))
            return to
        }

        /// A route reader's call: with its distance written, a read declared as any other (`declare`); with it worked
        /// out, the route it reads resolved before the run as a read of its own (`routeRead`) and read at the distance
        /// the run works out (`Op.route`), as `Context.readRoute` reads it.
        private func routeCall(_ callee: Callee, _ args: [Expression], _ b: inout Builder, params: Int?, at offset: Int) -> Int? {
            if Compiled.declaredRead(callee, args, at: offset) != nil { return declare(callee, args, &b, at: offset) }
            let named: String?
            if args.count == 2, case .quoted(let name) = args[0].kind { named = name } else { named = nil }
            guard args.count == 1 || named != nil else { return nil }
            guard let d = operand(args[args.count - 1], &b, params: params) else { return nil }
            let k = number(Read(what: Compiled.routeRead, name: named ?? "", copy: nil, offset: offset))
            b.reads.insert(k)
            let to = b.register()
            b.code.append(.route(to, k, d, callee.name == "route_heading"))
            return to
        }

        /// The `what` of a read that resolves a route alone, which no formula writes: its `name` a route's `id`, or
        /// empty for the route of the use the formula's thing rides with, as `Context.readRoute` finds it.
        static let routeRead = "route"

        /// The read a reader's call makes, as `Context.read`, `readOutline`, `readPair`, `readRoute`, `readJoint`,
        /// `material`, `jaunt` and `hang` make it, where every argument is written: a name in quotes, a copy as a
        /// whole number, a share or a distance as a number. Nil for any other, which the tree works out or refuses.
        static func declaredRead(_ callee: Callee, _ args: [Expression], at offset: Int) -> Read? {
            let f = callee.name
            func quoted(_ e: Expression) -> String? {
                if case .quoted(let s) = e.kind, !s.isEmpty { return s }
                return nil
            }
            func copy(_ e: Expression) -> Int? {
                guard case .number(let k) = e.kind, k >= 0, k == k.rounded(), k < 1e9 else { return nil }
                return Int(k)
            }
            func finite(_ e: Expression) -> Double? {
                guard case .number(let d) = e.kind, d.isFinite else { return nil }
                return d
            }
            switch callee.kind {
            case .reader, .vel:
                if args.isEmpty { return Bingo.ownReaders.contains(f) ? Read(what: f, name: "", copy: nil, offset: offset) : nil }
                guard args.count <= 2, let name = quoted(args[0]) else { return nil }
                if args.count == 1 { return Read(what: f, name: name, copy: nil, offset: offset) }
                guard let k = copy(args[1]) else { return nil }
                return Read(what: f, name: name, copy: k, offset: offset)
            case .outline:
                let at = Bingo.outlineCopyIndex(f)
                guard args.count >= at, args.count <= at + 1, case .quoted(let name) = args[0].kind else { return nil }
                var share: Double?
                if f != "length" {
                    guard let s = finite(args[1]) else { return nil }
                    share = s
                }
                var k: Int?
                if args.count == at + 1 {
                    guard let c = copy(args[at]) else { return nil }
                    k = c
                }
                return Read(what: f, name: name, copy: k, offset: offset, share: share)
            case .pair:
                guard let two = Bingo.pair(args), !two.contains(where: { $0.name.isEmpty }) else { return nil }
                var copies: [Int?] = []
                for thing in two {
                    guard let e = thing.copy else { copies.append(nil); continue }
                    guard let k = copy(e) else { return nil }
                    copies.append(k)
                }
                return Read(what: f, name: two[0].name, copy: copies[0], offset: offset, second: two[1].name, secondCopy: copies[1])
            case .route:
                let named: String?
                if args.count == 2, case .quoted(let name) = args[0].kind { named = name } else { named = nil }
                guard args.count == 1 || named != nil, let d = finite(args[args.count - 1]) else { return nil }
                return Read(what: f, name: named ?? "", copy: nil, offset: offset, share: d)
            case .joint:
                guard args.count == 1, let name = quoted(args[0]) else { return nil }
                return Read(what: f, name: name, copy: nil, offset: offset)
            case .material:
                guard args.count == 2, case .quoted(let name) = args[0].kind, case .quoted(let key) = args[1].kind,
                      Material.keys.contains(key) else { return nil }
                return Read(what: "material", name: name, copy: nil, offset: offset, key: key)
            case .jaunt, .hang:
                guard args.count <= 1 else { return nil }
                var name = ""
                if args.count == 1 {
                    guard case .quoted(let q) = args[0].kind else { return nil }
                    name = q
                }
                return Read(what: f, name: name, copy: nil, offset: offset)
            default:
                return nil
            }
        }

        /// A number of the thing the formula is on, the `k`th of `Own`, read from what the frame carries.
        private func own(_ k: Int, _ b: inout Builder) -> Int {
            readsOwn = true
            let to = b.register()
            b.code.append(.own(to, k))
            return to
        }

        /// A list function, as `Context.listCall` works it out. Its list is fixed for the program, so it is resolved
        /// here by the tree's own `Context.list`: `count`, `total`, `most` and `least` are its constant values, and
        /// `item` reads the resolved list's values by its index when it runs. A list the tree would not resolve, a
        /// list of words or of rows to `item`, and `column` as a value all yield, and the tree gives the refusal.
        private func listCall(_ f: String, _ args: [Expression], _ b: inout Builder, params: Int?) -> Int? {
            let values: [Value]
            switch listFound(f, args, slots: b.slots, params: params) {
            case nil: return b.yielding()
            case .constant(let v): return b.constant(v)
            case .items(let found): values = found
            }
            guard let k = operand(args[1], &b, params: params) else { return nil }
            let to = b.register()
            b.items.append(values)
            b.code.append(.item(to, b.items.count - 1, k))
            b.code.append(.finite(to))
            return to
        }

        /// What a list function's list gives where it is compiled: the constant `count`, `total`, `most` or `least`
        /// is, or the values `item` reads.
        enum ListFound {
            case constant(Value)
            case items([Value])
        }

        /// The list function `f` of `args` resolved for the program; nil where it yields. `slots` are the loop
        /// indices bound where it is written and `params` the count of the `fn`'s parameters.
        func listFound(_ f: String, _ args: [Expression], slots: [Int: Int], params: Int?) -> ListFound? {
            guard f != "column", let held = listHeld, args.count == (f == "item" ? 2 : 1), !boundLocal(args[0], slots, params: params) else {
                return nil
            }
            var context = Context(held: held)
            guard f == "item" else {
                guard let v = try? context.listCall(f, args, at: 0), Row.finite(v) else { return nil }
                return .constant(v)
            }
            guard let found = (try? context.list(args[0])) ?? nil, found.list.kind != .words, found.list.kind != .rows else { return nil }
            var values: [Value] = []
            for item in found.list.items {
                switch item {
                case .number(let x): values.append(.number(x))
                case .point(let x, let y): values.append(.point(x, y))
                case .word: return nil
                }
            }
            return .items(values)
        }

        /// Whether a list argument is, or takes its list from, a local bound where it is read, a `fn`'s parameter or a
        /// loop's index, which the tree reads as a value and refuses as a list.
        private func boundLocal(_ e: Expression, _ slots: [Int: Int], params: Int?) -> Bool {
            switch e.kind {
            case .local(let slot, _):
                return slots[slot] != nil || params.map { slot < $0 } ?? false
            case .call(let c, let args) where c.symbol == .column && program.functionIndex[.column] == nil:
                return args.first.map { boundLocal($0, slots, params: params) } ?? false
            default:
                return false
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
            let routine = Routine(b, result: r, fn: fnCount, symbol: s)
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
            /// `travel` as the formula reads it in this frame, read off the scene before the run; nil where it reads
            /// none or the read refuses, and a read of it yields to the tree, which gives the refusal.
            var travel: Value? = nil
            /// The numbers of the thing the formula is on that `Op.own` reads; nil where the program reads none or
            /// the formula is on no thing, and a read of one yields to the tree, which gives the refusal.
            var own: Own? = nil
            /// The program's reads the routine reaches, each read off the scene before the run, by the read's number
            /// (`Compiled.reads`); nil where the frame fills none, and a read yields to the tree.
            var filled: UnsafePointer<Value>? = nil
            /// The routes the routine's route reads resolve (`Op.route`), by the read's number, beside `filled`.
            var routes: UnsafePointer<Route?>? = nil
            /// Whether the formula is worked out where the file is read, with no frame: `t`, `pose`, `place` and a
            /// moving param yield there, and the tree gives its refusal.
            var atLoad = false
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
            /// The kept `let`s that hold a list, each in a copy of this row's own (`List.owned`), made the first time the
            /// row reads it: a kept value never changes once the program is shared, and a list read from the program's
            /// table by every thread at once costs each thread its wait on the one buffer's count. One slot a `let`, in
            /// storage of the row's own as its registers are, so a read of a `let` that holds no list costs one load.
            private let ownLists: UnsafeMutablePointer<List?>
            private let ownCount: Int
            private var fnBusy: [Bool] = []
            /// The numbers a bare form runs on (`BingoBare.swift`), grown to what a form needs before it runs.
            var slots: UnsafeMutablePointer<Double>
            var slotCapacity = 256
            /// The number of the run under way, one more for each formula worked out.
            private var run: UInt64 = 0
            /// How many calls of a file's `fn` this row has made, for the profile.
            var calls = 0
            /// How many calls of a kept `fn` this row has answered from what was kept, for the profile.
            var answered = 0
            /// Whether a formula of this row is being worked out: one met again while it is, through a param or the tree
            /// posing another thing of the use, is worked out on the tree.
            var running = false
            /// Turns left before the load's stop is read again (`LoadStop.interval`), charged by a loop's stretch where
            /// it ends, so loops nested in one another count together and no turn counts itself.
            private var untilStop = LoadStop.interval

            init(_ compiled: Compiled) {
                self.compiled = compiled
                capacity = 64
                registers = .allocate(capacity: capacity)
                registers.initialize(repeating: .number(0), count: capacity)
                slots = .allocate(capacity: slotCapacity)
                slots.initialize(repeating: 0, count: slotCapacity)
                let n = compiled.letSymbols.count
                lets = Array(repeating: .number(0), count: n)
                stamps = Array(repeating: 0, count: n)
                valid = Array(repeating: false, count: n)
                letBusy = Array(repeating: false, count: n)
                ownCount = Swift.max(n, 1)
                ownLists = .allocate(capacity: ownCount)
                ownLists.initialize(repeating: nil, count: ownCount)
            }

            deinit {
                registers.deinitialize(count: capacity)
                registers.deallocate()
                slots.deallocate()
                ownLists.deinitialize(count: ownCount)
                ownLists.deallocate()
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
            func run<H: FlatHost>(_ routine: Routine, _ kept: H, _ frame: Frame) -> Value? {
                guard !running else { return nil }
                running = true
                defer { running = false }
                run &+= 1
                guard exec(routine, 0, kept, frame) else { return nil }
                return registers[routine.result]
            }

            /// `routine`, a `fn`'s of two numbers, called with `a` and `b` in `frame`, as a call of it from a
            /// formula is: its value, or nil where it yields or is not finite.
            func run<H: FlatHost>(fn routine: Routine, _ a: Double, _ b: Double, _ kept: H, _ frame: Frame) -> Value? {
                guard !running, a.isFinite, b.isFinite else { return nil }
                running = true
                defer { running = false }
                run &+= 1
                if routine.fn >= fnBusy.count { fnBusy.append(contentsOf: repeatElement(false, count: routine.fn + 1 - fnBusy.count)) }
                ensure(routine.width)
                registers[0] = .number(a)
                registers[1] = .number(b)
                if bare(routine, from: 0, count: 2, to: routine.result, kept) { return registers[routine.result] }
                fnBusy[routine.fn] = true
                calls &+= 1
                let ok = exec(routine, 0, kept, frame)
                fnBusy[routine.fn] = false
                guard ok, Row.finite(registers[routine.result]) else { return nil }
                return registers[routine.result]
            }

            /// `routine`, a loop's (`Compiled.loopRoutine`) of `body` with its index at `slot`, run with `locals` and
            /// `count` in its first registers: a `sum` in its bare form where it has one, else on the registers.
            func run<H: FlatHost>(loop routine: Routine, slot: Int, body: Expression, gather: Bool, _ locals: ArraySlice<Value?>, count: Double, _ kept: H, _ frame: Frame) -> Value? {
                guard !running else { return nil }
                running = true
                defer { running = false }
                run &+= 1
                ensure(routine.width)
                var at = 0
                for local in locals {
                    guard let local else { return nil }
                    registers[at] = local
                    at += 1
                }
                registers[at] = .number(count)
                if !gather, bareLoop(routine, slot: slot, body: body, count: at + 1, kept) { return registers[routine.result] }
                guard exec(routine, 0, kept, frame) else { return nil }
                return registers[routine.result]
            }

            static func finite(_ v: Value) -> Bool {
                switch v {
                case .number(let d): return d.isFinite
                case .point(let x, let y): return x.isFinite && y.isFinite
                case .point3(let x, let y, let z): return x.isFinite && y.isFinite && z.isFinite
                default: return true
                }
            }

            /// The kept `let` `n`'s list `parts` as this row reads it: in a copy of its own, kept for later reads. Out of
            /// line, since a list is read so the first time alone, and a kept number moves straight to its register.
            @inline(never)
            private func ownList(_ parts: List, _ n: Int) -> Value {
                let own = parts.owned()
                ownLists[n] = own
                return .list(own)
            }

            /// The `let` `n`'s value in this run, worked out where its stamp is not the frame's.
            private func letValue<H: FlatHost>(_ n: Int, _ top: Int, _ kept: H, _ f: Frame) -> Value? {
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

            private func exec<H: FlatHost>(_ r: Routine, _ base: Int, _ kept: H, _ f: Frame) -> Bool {
                ensure(base + r.width)
                let code = r.code
                var pc = 0
                while pc < code.count {
                    switch code[pc] {
                    case .constant(let to, let k):
                        registers[base + to] = r.constants[k]
                    case .time(let to):
                        guard !f.atLoad else { return false }
                        registers[base + to] = .number(f.t)
                    case .pose(let to):
                        guard !f.atLoad else { return false }
                        registers[base + to] = f.pose
                    case .place(let to):
                        guard let p = f.place else { return false }
                        registers[base + to] = p
                    case .travel(let to):
                        guard let v = f.travel else { return false }
                        registers[base + to] = v
                    case .own(let to, let k):
                        guard let o = f.own else { return false }
                        registers[base + to] = .number(o[k])
                    case .declared(let to, let k):
                        guard let filled = f.filled else { return false }
                        registers[base + to] = filled[k]
                    case .route(let to, let k, let d, let heading):
                        guard let routes = f.routes, let route = routes[k], case .number(let x) = registers[base + d], x.isFinite else { return false }
                        if heading {
                            registers[base + to] = .number(Scene.heading(of: route, at: x))
                        } else {
                            let p = route.point(at: x)
                            registers[base + to] = .point3(p.x, p.y, p.z)
                        }
                    case .copy(let to, let isN):
                        guard let each = kept.flatEach else { return false }
                        registers[base + to] = .number(Double(isN ? each.n : each.i))
                    case .param(let to, let s):
                        guard let param = f.param, let v = try? param(r.symbols[s]) else { return false }
                        registers[base + to] = v
                    case .letValue(let to, let n):
                        if let own = ownLists[n] {
                            registers[base + to] = .list(own)
                        } else if let v = compiled.keptValues[n] {
                            if case .list(let parts) = v { registers[base + to] = ownList(parts, n) } else { registers[base + to] = v }
                        } else {
                            guard let v = letValue(n, base + r.width, kept, f) else { return false }
                            registers[base + to] = v
                        }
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
                            guard let v = try? Bingo.arithmetic(op, registers[base + a], registers[base + c], at: 0), Row.finite(v) else { return false }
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
                        guard call(r, r.callees[k], to, base + from, count, base, kept, f) else { return false }
                    case .keptCall(let to, let k, let from, let count, let s):
                        // As the tree keeps them: a call with numbers alone, in a scope with no `missing`.
                        var key: KeptToken.Call?
                        if kept.keepsAnswers, let answers = compiled.answers {
                            var numbers: [Double] = []
                            numbers.reserveCapacity(count)
                            for j in 0..<count {
                                guard case .number(let d) = registers[base + from + j] else { break }
                                numbers.append(d)
                            }
                            if numbers.count == count {
                                let call = KeptToken.Call(fn: r.symbols[s], numbers: numbers)
                                if let known = answers.answer(call) {
                                    registers[base + to] = known
                                    answered &+= 1
                                    break
                                }
                                key = call
                            }
                        }
                        guard call(r, r.callees[k], to, base + from, count, base, kept, f) else { return false }
                        if let key { compiled.answers?.keep(registers[base + to], for: key) }
                    case .ease(let to, let k, let a):
                        guard case .number(let x) = registers[base + a] else { return false }
                        registers[base + to] = .number(r.curves[k].value(x))
                    case .format(let to, let k, let a):
                        guard case .number(let x) = registers[base + a] else { return false }
                        registers[base + to] = .word(Bingo.formatted(x, r.texts[k]))
                    case .item(let to, let k, let a):
                        let values = r.items[k]
                        guard case .number(let at) = registers[base + a], at >= 0, at == at.rounded(), at < Double(values.count) else { return false }
                        registers[base + to] = values[Int(at)]
                    case .tree(let to, let k):
                        guard let v = kept.tree(r.expressions[k], f) else { return false }
                        registers[base + to] = v
                    case .yield:
                        return false
                    case .finite(let at):
                        guard Row.finite(registers[base + at]) else { return false }
                    case .loopCount(let c):
                        guard case .number(let d) = registers[base + c], d >= 0, d <= Bingo.totalLimit, d == d.rounded() else { return false }
                    case .loopStart(let k, let limit, let stretch, let c):
                        guard case .number(let d) = registers[base + c] else { return false }
                        // A stopped load yields to the tree, which throws its stop at its first turn.
                        if untilStop <= 0 {
                            if LoadStop.stopping { return false }
                            untilStop = LoadStop.interval
                        }
                        registers[base + k] = .number(0)
                        registers[base + stretch] = .number(0)
                        registers[base + limit] = .number(Swift.min(d, Double(untilStop)))
                    case .loopTest(let k, let limit, let stretch, let c, let target):
                        guard case .number(let j) = registers[base + k], case .number(let m) = registers[base + limit] else { return false }
                        if j >= m {
                            guard case .number(let s) = registers[base + stretch], case .number(let d) = registers[base + c] else { return false }
                            untilStop -= Int(m - s)
                            if j >= d {
                                pc = target
                                continue
                            }
                            if untilStop <= 0 {
                                if LoadStop.stopping { return false }
                                untilStop = LoadStop.interval
                            }
                            registers[base + stretch] = .number(j)
                            registers[base + limit] = .number(Swift.min(d, j + Double(untilStop)))
                        }
                    case .loopNext(let k, let target):
                        guard case .number(let j) = registers[base + k] else { return false }
                        registers[base + k] = .number(j + 1)
                        pc = target
                        continue
                    case .sumStart(let acc):
                        // A word stands for no term yet: a term is never one.
                        registers[base + acc] = .word("")
                    case .sumAdd(let acc, let v):
                        let term = registers[base + v]
                        switch (registers[base + acc], term) {
                        case (_, .word): return false
                        case (.word, _): registers[base + acc] = term
                        case (.number(let a), .number(let b)): registers[base + acc] = .number(a + b)
                        case (.point(let ax, let ay), .point(let bx, let by)): registers[base + acc] = .point(ax + bx, ay + by)
                        case (.point3(let ax, let ay, let az), .point3(let bx, let by, let bz)): registers[base + acc] = .point3(ax + bx, ay + by, az + bz)
                        default: return false
                        }
                    case .sumEnd(let acc):
                        if case .word = registers[base + acc] { registers[base + acc] = .number(0) }
                        guard Row.finite(registers[base + acc]) else { return false }
                    case .gatherStart(let acc, let c):
                        // A list past half the Mac's memory yields to the tree, which refuses it in words.
                        var parts = List()
                        if case .number(let d) = registers[base + c] {
                            guard Bingo.listTooLarge(count: d, width: 8) == nil else { return false }
                            parts.reserveCapacity(Int(d))
                        }
                        registers[base + acc] = .list(parts)
                    case .gatherAdd(let acc, let v):
                        guard case .list(var parts) = registers[base + acc] else { return false }
                        registers[base + acc] = .number(0)
                        if parts.isEmpty, Bingo.listTooLarge(count: Double(parts.wanted), width: List.width(of: registers[base + v])) != nil { return false }
                        parts.append(registers[base + v])
                        registers[base + acc] = .list(parts)
                    case .gatherEnd(let acc):
                        guard case .list(let parts) = registers[base + acc] else { return false }
                        if parts.count == 2, case .number(let x) = parts[0], case .number(let y) = parts[1] {
                            guard x.isFinite, y.isFinite else { return false }
                            registers[base + acc] = .point(x, y)
                        } else if parts.count == 3, case .number(let x) = parts[0], case .number(let y) = parts[1], case .number(let z) = parts[2] {
                            guard x.isFinite, y.isFinite, z.isFinite else { return false }
                            registers[base + acc] = .point3(x, y, z)
                        }
                    }
                    pc += 1
                }
                return true
            }

            /// `callee`, a `fn`'s routine, called with the `count` values from register `from`, by `r`'s routine
            /// running at `base`, its value put in `r`'s register `to`: false where it yields or reaches itself.
            private func call<H: FlatHost>(_ r: Routine, _ callee: Routine, _ to: Int, _ from: Int, _ count: Int, _ base: Int, _ kept: H, _ f: Frame) -> Bool {
                if callee.fn >= fnBusy.count { fnBusy.append(contentsOf: repeatElement(false, count: callee.fn + 1 - fnBusy.count)) }
                guard !fnBusy[callee.fn] else { return false }
                if bare(callee, from: from, count: count, to: base + to, kept) { return true }
                let top = base + r.width
                ensure(top + callee.width)
                for j in 0..<count { registers[top + j] = registers[from + j] }
                fnBusy[callee.fn] = true
                calls &+= 1
                let ok = exec(callee, top, kept, f)
                fnBusy[callee.fn] = false
                guard ok else { return false }
                registers[base + to] = registers[top + callee.result]
                return true
            }

            /// A built-in called boxed, as the tree calls it, with the formula's scope: its value, or nil where it refuses.
            private func boxed<H: FlatHost>(_ fn: Function, _ from: Int, _ count: Int, _ kept: H) -> Value? {
                var values: [Value] = []
                values.reserveCapacity(count)
                for j in 0..<count { values.append(registers[from + j]) }
                return kept.apply(fn, values)
            }

            /// A built-in on its numeric body, where its values are of the kinds it takes and it would refuse none of
            /// them; nil otherwise, where it is called boxed.
            static func native(_ native: Native, _ v: UnsafeMutablePointer<Value>, _ count: Int) -> Value? {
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
                case .gauss:
                    guard count == 2, let d = number(0), let s = number(1), s != 0 else { return nil }
                    return .number(Bingo.gaussian(d, s))
                case .superellipse:
                    guard count == 4, let a = number(0), let w = number(1), let d = number(2), let e = number(3), w > 0, d > 0, e > 0 else { return nil }
                    return .number(Bingo.superellipse(a, w, d, e))
                case .cross:
                    guard count == 2, case .point3(let ax, let ay, let az) = v[0], case .point3(let bx, let by, let bz) = v[1] else { return nil }
                    let c = Bingo.cross3(ax, ay, az, bx, by, bz)
                    return .point3(c.x, c.y, c.z)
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

/// What a flat program runs against beside its frame: the copy it is in, the tree a `tree` instruction works its
/// expression out on, and the scope a built-in called boxed is given. A `frame` formula's is its `Kept`; a formula
/// worked out where the file is read has its scope alone (`LoadHost`).
protocol FlatHost {
    var flatEach: (i: Int, n: Int)? { get }
    /// Whether a kept `fn`'s answers are read and kept, as the tree reads them only in a scope with no `missing`.
    var keepsAnswers: Bool { get }
    func tree(_ e: Bingo.Expression, _ f: Bingo.Compiled.Frame) -> Bingo.Value?
    func apply(_ fn: Bingo.Function, _ values: [Bingo.Value]) -> Bingo.Value?
}

extension Bingo.Kept: FlatHost {
    // Each read through the box, field by field: the flat program asks these at every instruction that needs them.
    var flatEach: (i: Int, n: Int)? { held.scope.each }
    var keepsAnswers: Bool { held.scope.keepsCalls && held.scope.missing == nil }

    func tree(_ e: Bingo.Expression, _ f: Bingo.Compiled.Frame) -> Bingo.Value? {
        try? evaluate(expression: e, t: f.t, pose: f.pose, place: f.place, read: Bingo.Compiled.noRead, strict: f.strict, param: f.param, use: f.use)
    }

    func apply(_ fn: Bingo.Function, _ values: [Bingo.Value]) -> Bingo.Value? { try? fn.apply(values, held.scope) }
}

/// A formula worked out where the file is read: its scope, held once in a box so the run retains no table of it.
struct LoadHost: FlatHost {
    let held: Bingo.Context.Held
    /// Whether a kept `fn`'s answers are read and kept; false while the kept `let`s are worked out.
    var answers = true
    /// The frame and leniency of the context that handed a loop over: a `frame` formula's frame rides on its context
    /// and not on its held scope, so a part of the loop worked out on the tree reads the frame the loop was met in.
    /// Held by pointer, valid for the loop's run alone, so the host stays three words and copies as one.
    var now: UnsafePointer<Bingo.Now?>? = nil
    var lenient = false

    var flatEach: (i: Int, n: Int)? { held.scope.each }
    var keepsAnswers: Bool { answers && held.scope.keepsCalls && held.scope.missing == nil }

    func tree(_ e: Bingo.Expression, _ f: Bingo.Compiled.Frame) -> Bingo.Value? {
        var context = Bingo.Context(held: held)
        if let frame = now?.pointee { context.now = frame }
        context.lenient = lenient
        return try? context.value(e)
    }

    func apply(_ fn: Bingo.Function, _ values: [Bingo.Value]) -> Bingo.Value? {
        let box = held
        return try? fn.apply(values, box.scope)
    }
}

extension Bingo.Compiled.Link {
    /// The formula `kept` worked out flat in a frame: its value exactly as the tree gives it, or nil where it yields
    /// and is worked out on the tree. Each read the routine declares is read through `fill` before the run, as the
    /// tree's reader reads it; a read that refuses makes the whole formula the tree's, which words the refusal, so a
    /// read in a branch the tree does not take refuses nothing ([B10], [B11] of the arc's brief).
    func run(_ kept: Bingo.Kept, t: Double, pose: Bingo.Value, place: Bingo.Value?, strict: Bool, use: Int,
             param: ((Bingo.Symbol) throws -> Bingo.Value)?, travel: Bingo.Value? = nil, own: Bingo.Compiled.Own? = nil,
             fill: (Bingo.Read) throws -> Bingo.Value = { _ in throw Bingo.Failure(offset: 0, expected: "a read") },
             route: (Bingo.Read) throws -> Route = { _ in throw Bingo.Failure(offset: 0, expected: "a route") }) -> Bingo.Value? {
        guard !reads.isEmpty else { return run(kept, t: t, pose: pose, place: place, strict: strict, use: use, param: param, travel: travel, own: own, filled: nil, routes: nil) }
        // The reads are made before the row is taken, so a read that works another formula of the row out flat
        // finds it free, and into room of this call's own, which no such formula writes. A read that resolves a route
        // fills the routes beside the values (`Op.route`).
        return withUnsafeTemporaryAllocation(of: Bingo.Value.self, capacity: span) { room -> Bingo.Value? in
            let base = room.baseAddress!
            base.initialize(repeating: .number(0), count: span)
            defer { base.deinitialize(count: span) }
            return withUnsafeTemporaryAllocation(of: Route?.self, capacity: span) { held -> Bingo.Value? in
                let routes = held.baseAddress!
                routes.initialize(repeating: nil, count: span)
                defer { routes.deinitialize(count: span) }
                for (k, r) in reads {
                    if r.what == Bingo.Compiled.routeRead {
                        guard let found = try? route(r) else { return nil }
                        routes[k] = found
                    } else {
                        guard let v = try? fill(r) else { return nil }
                        base[k] = v
                    }
                }
                return run(kept, t: t, pose: pose, place: place, strict: strict, use: use, param: param, travel: travel, own: own,
                           filled: UnsafePointer(base), routes: UnsafePointer(routes))
            }
        }
    }

    private func run(_ kept: Bingo.Kept, t: Double, pose: Bingo.Value, place: Bingo.Value?, strict: Bool, use: Int,
                     param: ((Bingo.Symbol) throws -> Bingo.Value)?, travel: Bingo.Value?, own: Bingo.Compiled.Own?,
                     filled: UnsafePointer<Bingo.Value>?, routes: UnsafePointer<Route?>?) -> Bingo.Value? {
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
        var frame = Bingo.Compiled.Frame(t: t, pose: pose, place: place, strict: strict, use: use, param: param, memo: memo)
        frame.travel = travel
        frame.own = own
        frame.filled = filled
        frame.routes = routes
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

extension Bingo.Compiled {
    /// The program's reads `routine` reaches, itself and through the `let`s it reads and theirs, under `lock`.
    func readsReached(_ routine: Routine) -> Set<Int> {
        lock.lock()
        defer { lock.unlock() }
        var out = routine.reads
        var seen = Set<Int>()
        var pending = Array(routine.lets)
        while let n = pending.popLast() {
            guard seen.insert(n).inserted, let l = letRoutines[n] else { continue }
            out.formUnion(l.reads)
            pending.append(contentsOf: l.lets)
        }
        return out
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
