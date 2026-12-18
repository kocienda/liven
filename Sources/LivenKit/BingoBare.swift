import Foundation

extension Bingo.Compiled {
    /// A file's `fn` in its bare form: the same routine over bare `Double` slots, for one set of kinds its values are
    /// called with, each a number, a point or a point in depth in one, two or three slots. It exists only where
    /// every value in the body is proved one of those kinds when it is compiled; a body that holds a word, a list,
    /// a turn or a transform, reads a frame, a moving param or a `let` that is not kept, or reaches the tree has
    /// none, and runs on the `Value` registers as before. A call from one bare form to another passes its numbers
    /// as they are; a call from a `Value` routine boxes at its edge (`Row.bare`). It gives exactly what the `Value`
    /// routine gives or fails, and the `Value` routine is then run in its place: its arithmetic and its built-ins'
    /// numeric bodies are the same, with the same finite checks.
    final class Bare {
        /// An instruction over slots numbered from the form's window. A value of `n` slots is `n` numbers in a row.
        enum Op {
            case number(Int, Double)
            /// `i`, or `n` where true.
            case each(Int, Bool)
            case move(Int, Int, Int)
            case negate(Int, Int, Int)
            case arith(Int, Arith, Int, Int)
            /// Two points added, or one taken from the other where true: to, the two, their slots.
            case points(Int, Int, Int, Int, Bool)
            /// A point times a number, or over it where true: to, the point, the number, the point's slots.
            case scale(Int, Int, Int, Int, Bool)
            case compare(Int, Comparison, Int, Int)
            /// `v[k]` of a point: to, the point, `k`, the point's slots.
            case component(Int, Int, Int, Int)
            /// `v[k]` of a kept list, or `item(list, k)`: to, the table, `k`.
            case table(Int, Int, Int)
            case jumpIfZero(Int, Int)
            case jump(Int)
            /// A built-in on its numeric body: to, the built-in, its first value, how many values, and the slots
            /// of the points among them.
            case native(Int, Native, Int, Int, Int)
            /// A call of another bare form: to, the form, the first of its values' slots, how many slots.
            case call(Int, Int, Int, Int)
            case ease(Int, Int, Int)
            case loopCount(Int)
            case loopStart(Int)
            case loopTest(Int, Int, Int)
            case loopNext(Int, Int)
            case sumStart(Int)
            /// A term added: the total, the term, its slots, and the loop's index, whose first term stands alone.
            case sumAdd(Int, Int, Int, Int)
            /// The total at the end: the total, the count, its slots.
            case sumEnd(Int, Int, Int)
            case finite(Int, Int)
        }

        /// A list of values of one kind, each `stride` numbers: a kept `let`'s list, or a list `item` reads.
        final class Table {
            let base: UnsafeMutablePointer<Double>
            let stride: Int
            let count: Int

            init?(_ values: Bingo.List) {
                guard let first = values.first, let stride = Bare.slots(of: first) else { return nil }
                var numbers: [Double] = []
                switch values.storage {
                // A packed list is already the doubles a table holds.
                case .numbers(let d), .points(let d), .points3(let d): numbers = d
                case .values(let all):
                    numbers.reserveCapacity(all.count * stride)
                    for v in all {
                        switch v {
                        case .number(let d) where stride == 1: numbers.append(d)
                        case .point(let x, let y) where stride == 2: numbers.append(x); numbers.append(y)
                        case .point3(let x, let y, let z) where stride == 3: numbers.append(x); numbers.append(y); numbers.append(z)
                        default: return nil
                        }
                    }
                }
                self.stride = stride
                count = values.count
                base = .allocate(capacity: numbers.count)
                base.initialize(from: numbers, count: numbers.count)
            }

            deinit { base.deallocate() }
        }

        struct TableRef {
            let base: UnsafeMutablePointer<Double>
            let stride: Int
            let count: Int
        }

        let code: UnsafeMutablePointer<Op>
        let count: Int
        /// How many slots its window holds, its parameters first, and how many it and the deepest chain of forms it
        /// calls need together.
        let width: Int
        let need: Int
        let result: Int
        let resultSlots: Int
        let callees: [Bare]
        let calleeRefs: UnsafeMutablePointer<Unmanaged<Bare>>
        let tables: [Table]
        let tableRefs: UnsafeMutablePointer<TableRef>
        let curves: [Curve]
        /// Whether it calls, itself or through the forms it calls, a `fn` whose answers are kept by its numbers.
        let reachesKept: Bool

        init(_ b: BareBuilder, result: Int, resultSlots: Int) {
            count = b.code.count
            code = .allocate(capacity: Swift.max(count, 1))
            code.initialize(from: b.code, count: count)
            width = b.width
            need = b.width + (b.callees.map(\.need).max() ?? 0)
            self.result = result
            self.resultSlots = resultSlots
            callees = b.callees
            calleeRefs = .allocate(capacity: Swift.max(b.callees.count, 1))
            for (k, c) in b.callees.enumerated() { (calleeRefs + k).initialize(to: Unmanaged.passUnretained(c)) }
            tables = b.tables
            tableRefs = .allocate(capacity: Swift.max(b.tables.count, 1))
            for (k, t) in b.tables.enumerated() { (tableRefs + k).initialize(to: TableRef(base: t.base, stride: t.stride, count: t.count)) }
            curves = b.curves
            reachesKept = b.reachesKept
        }

        deinit {
            code.deinitialize(count: count)
            code.deallocate()
            calleeRefs.deallocate()
            tableRefs.deallocate()
        }

        /// How many slots a value takes, nil for one that is no number, point or point in depth.
        static func slots(of v: Bingo.Value) -> Int? {
            switch v {
            case .number: return 1
            case .point: return 2
            case .point3: return 3
            default: return nil
            }
        }

        /// The kinds a form is called with as one number, two bits a value.
        static func signature(_ kinds: [Int]) -> UInt64 {
            kinds.reduce(UInt64(0)) { $0 << 2 | UInt64($1) }
        }

        static func kinds(of signature: UInt64, count: Int) -> [Int] {
            (0..<count).map { Int(signature >> UInt64(2 * (count - 1 - $0)) & 3) }
        }
    }

    /// A bare form as it is written.
    struct BareBuilder {
        var code: [Bare.Op] = []
        var width = 0
        var callees: [Bare] = []
        var tables: [Bare.Table] = []
        var curves: [Curve] = []
        /// Each parameter's first slot and its slots.
        var params: [(at: Int, slots: Int)] = []
        /// The slot each `sum`'s index is bound to, by its slot in the tree, while its body is compiled.
        var slots: [Int: Int] = [:]
        var reachesKept = false

        mutating func take(_ n: Int) -> Int {
            width += n
            return width - n
        }

        mutating func constant(_ v: Bingo.Value) -> (at: Int, slots: Int)? {
            switch v {
            case .number(let d):
                let to = take(1)
                code.append(.number(to, d))
                return (to, 1)
            case .point(let x, let y):
                let to = take(2)
                code.append(.number(to, x))
                code.append(.number(to + 1, y))
                return (to, 2)
            case .point3(let x, let y, let z):
                let to = take(3)
                code.append(.number(to, x))
                code.append(.number(to + 1, y))
                code.append(.number(to + 2, z))
                return (to, 3)
            default:
                return nil
            }
        }
    }

    struct BareKey: Hashable {
        let fn: Bingo.Symbol
        let signature: UInt64
    }

    /// The bare forms of one program, with what is known to have none. A form that has none only because a `let`
    /// it reads is not kept yet is asked for again once another `let` is kept, until the kept values are sealed.
    struct BareTable {
        var known: [BareKey: Bare?] = [:]
        var busy: Set<Bingo.Symbol> = []
        var waiting: [BareKey] = []
        /// Whether a form being compiled met a `let` with no kept value.
        var metUnkept = false
        var sealed = true
        /// One more for each kept value that let a waiting form be asked for again.
        var epoch = 0
        var tables: [Int: Bare.Table?] = [:]

        mutating func kept() {
            guard !waiting.isEmpty else { return }
            for key in waiting { known[key] = nil }
            waiting = []
            epoch += 1
        }
    }

    /// The bare form of `routine`, the `fn` `symbol`'s, for values of the kinds in `signature`; nil where it has none.
    func bare(_ routine: Routine, _ symbol: Bingo.Symbol, _ signature: UInt64, count: Int) -> Bare? {
        os_unfair_lock_lock(&routine.bareLock)
        for known in routine.bareKnown where known.signature == signature && (known.epoch < 0 || known.epoch == bares.epoch) {
            os_unfair_lock_unlock(&routine.bareLock)
            return known.bare
        }
        os_unfair_lock_unlock(&routine.bareLock)
        lock.lock()
        bares.metUnkept = false
        let made = bareRoutine(symbol, Bare.kinds(of: signature, count: count))
        let epoch = made == nil && bares.metUnkept && !bares.sealed ? bares.epoch : -1
        lock.unlock()
        os_unfair_lock_lock(&routine.bareLock)
        routine.bareKnown.removeAll { $0.signature == signature }
        routine.bareKnown.append((signature, made, epoch))
        os_unfair_lock_unlock(&routine.bareLock)
        return made
    }

    /// The bare form of the `fn` `s` for values of `kinds`, made the first time it is asked, under `lock`.
    private func bareRoutine(_ s: Bingo.Symbol, _ kinds: [Int]) -> Bare? {
        let key = BareKey(fn: s, signature: Bare.signature(kinds))
        if let known = bares.known[key] { return known }
        guard let fn = program.functionIndex[s], fn.params.count == kinds.count, !bares.busy.contains(s) else { return nil }
        bares.busy.insert(s)
        defer { bares.busy.remove(s) }
        var b = BareBuilder()
        for k in kinds { b.params.append((b.take(k), k)) }
        guard let r = bare(fn.body, &b) else {
            if bares.metUnkept, !bares.sealed { bares.waiting.append(key) }
            bares.known[key] = .some(nil)
            return nil
        }
        let made = Bare(b, result: r.at, resultSlots: r.slots)
        bares.known[key] = made
        return made
    }

    /// `e` compiled into `b`: where its value stands and how many slots it takes, nil where it is not proved a
    /// number, a point or a point in depth. It follows `compile`, case for case.
    private func bare(_ e: Bingo.Expression, _ b: inout BareBuilder) -> (at: Int, slots: Int)? {
        // Nested past what the stack holds: the `Value` routine takes it.
        if Cores.stackLow() { return nil }
        switch e.kind {
        case .number(let d):
            return b.constant(.number(d))
        case .quoted, .gather, .moment:
            return nil
        case .name(let s):
            return bareName(s, &b)
        case .local(let slot, _):
            if let r = b.slots[slot] { return (r, 1) }
            guard slot < b.params.count else { return nil }
            return b.params[slot]
        case .reserved(let r):
            return bareReserved(r, &b)
        case .point(let x, let y):
            guard let a = bare(x, &b), let c = bare(y, &b), a.slots == 1, c.slots == 1 else { return nil }
            return joined([a.at, c.at], &b)
        case .list(let parts):
            guard parts.count == 3 else { return nil }
            var from: [Int] = []
            for p in parts {
                guard let r = bare(p, &b), r.slots == 1 else { return nil }
                from.append(r.at)
            }
            return joined(from, &b)
        case .index(let v, let k):
            return bareIndex(v, k, &b)
        case .negate(let x):
            guard let a = bare(x, &b) else { return nil }
            let to = b.take(a.slots)
            b.code.append(.negate(to, a.at, a.slots))
            return (to, a.slots)
        case .chain(let first, let links):
            guard var a = bare(first, &b) else { return nil }
            for l in links {
                guard let c = bare(l.operand, &b), let v = bareBinary(l.op, a, c, &b) else { return nil }
                a = v
            }
            return a
        case .compare(let op, let x, let y):
            guard let a = bare(x, &b), let c = bare(y, &b), a.slots == 1, c.slots == 1 else { return nil }
            let to = b.take(1)
            b.code.append(.compare(to, op, a.at, c.at))
            return (to, 1)
        case .choose(let c, let x, let y):
            // A branch written as a word is the `Value` routine's to refuse.
            guard !Bingo.givesWord(x, program), !Bingo.givesWord(y, program), let cond = bare(c, &b), cond.slots == 1 else { return nil }
            let skip = b.code.count
            b.code.append(.jump(0))
            guard let a = bare(x, &b) else { return nil }
            let to = b.take(a.slots)
            b.code.append(.move(to, a.at, a.slots))
            let over = b.code.count
            b.code.append(.jump(0))
            b.code[skip] = .jumpIfZero(cond.at, b.code.count)
            guard let d = bare(y, &b), d.slots == a.slots else { return nil }
            b.code.append(.move(to, d.at, d.slots))
            b.code[over] = .jump(b.code.count)
            return (to, a.slots)
        case .call(let callee, let args):
            return bareCall(callee, args, &b)
        case .total(_, let slot, let count, let body):
            guard let c = bare(count, &b), c.slots == 1 else { return nil }
            return bareTotal(slot, counted: c.at, body, &b)
        }
    }

    /// A `sum` of `body` with its index at `slot`, its count already in slot `c`.
    private func bareTotal(_ slot: Int, counted c: Int, _ body: Bingo.Expression, _ b: inout BareBuilder) -> (at: Int, slots: Int)? {
        let k = b.take(1), acc = b.take(3)
        b.code.append(.loopCount(c))
        b.code.append(.sumStart(acc))
        b.code.append(.loopStart(k))
        let test = b.code.count
        b.code.append(.jump(0))
        let outer = b.slots[slot]
        b.slots[slot] = k
        let r = bare(body, &b)
        b.slots[slot] = outer
        guard let r else { return nil }
        b.code.append(.sumAdd(acc, r.at, r.slots, k))
        b.code.append(.loopNext(k, test))
        b.code[test] = .loopTest(k, c, b.code.count)
        b.code.append(.sumEnd(acc, c, r.slots))
        return (acc, r.slots)
    }

    /// The bare form of `routine`, a `sum`'s met on the tree walk (`loopRoutine`) with `body` its index at `slot`,
    /// for locals and a count of the kinds in `signature`, the count's last; nil where it has none. Kept on the
    /// routine by the kinds, as a `fn`'s forms are.
    func bareLoop(_ routine: Routine, slot: Int, body: Bingo.Expression, _ signature: UInt64, count: Int) -> Bare? {
        os_unfair_lock_lock(&routine.bareLock)
        for known in routine.bareKnown where known.signature == signature && (known.epoch < 0 || known.epoch == bares.epoch) {
            os_unfair_lock_unlock(&routine.bareLock)
            return known.bare
        }
        os_unfair_lock_unlock(&routine.bareLock)
        lock.lock()
        bares.metUnkept = false
        var b = BareBuilder()
        for k in Bare.kinds(of: signature, count: count) { b.params.append((b.take(k), k)) }
        var made: Bare?
        if let c = b.params.last, c.slots == 1, let r = bareTotal(slot, counted: c.at, body, &b) {
            made = Bare(b, result: r.at, resultSlots: r.slots)
        }
        let epoch = made == nil && bares.metUnkept && !bares.sealed ? bares.epoch : -1
        lock.unlock()
        os_unfair_lock_lock(&routine.bareLock)
        routine.bareKnown.removeAll { $0.signature == signature }
        routine.bareKnown.append((signature, made, epoch))
        os_unfair_lock_unlock(&routine.bareLock)
        return made
    }

    /// Numbers set side by side as a point, held finite as a point written out is.
    private func joined(_ from: [Int], _ b: inout BareBuilder) -> (at: Int, slots: Int) {
        let to = b.take(from.count)
        for (k, r) in from.enumerated() { b.code.append(.move(to + k, r, 1)) }
        b.code.append(.finite(to, from.count))
        return (to, from.count)
    }

    /// A free name, in `name`'s order: a kept `let`'s value is the constant it is; anything else has no bare form.
    private func bareName(_ s: Bingo.Symbol, _ b: inout BareBuilder) -> (at: Int, slots: Int)? {
        if listNames.contains(s.text), program.letIndex[s] == nil { return nil }
        if s.hole { return nil }
        if let n = letNumbers[s] {
            guard let v = keptValues[n] else {
                bares.metUnkept = true
                return nil
            }
            return b.constant(v)
        }
        if let v = beats[s] { return b.constant(.number(v)) }
        return nil
    }

    /// A name Bingo gives itself, in `reserved`'s order.
    private func bareReserved(_ r: Bingo.Reserved, _ b: inout BareBuilder) -> (at: Int, slots: Int)? {
        if listNames.contains(r.text) { return nil }
        switch r {
        case .i, .n:
            let to = b.take(1)
            b.code.append(.each(to, r == .n))
            return (to, 1)
        case .t, .pose:
            return nil
        case .pi, .frameW, .frameH:
            if let v = beats[r.symbol] { return b.constant(.number(v)) }
            if r == .pi { return b.constant(.number(Double.pi)) }
            if let frame { return b.constant(.number(r == .frameW ? frame.w : frame.h)) }
            return nil
        case .lightFrom, .lightAmount, .lightSky, .lightShine:
            if let v = beats[r.symbol] { return b.constant(.number(v)) }
            if let v = lightValues[r] { return b.constant(v) }
            return nil
        }
    }

    /// `v[k]`: a place of a kept list whose values are of one kind, read by its name, or of a point.
    private func bareIndex(_ v: Bingo.Expression, _ k: Bingo.Expression, _ b: inout BareBuilder) -> (at: Int, slots: Int)? {
        if case .name(let s) = v.kind, !(listNames.contains(s.text) && program.letIndex[s] == nil), !s.hole, let n = letNumbers[s] {
            guard let value = keptValues[n] else {
                bares.metUnkept = true
                return nil
            }
            if case .list(let parts) = value {
                if bares.tables[n] == nil { bares.tables[n] = .some(Bare.Table(parts)) }
                guard let table = bares.tables[n] ?? nil, let at = bare(k, &b), at.slots == 1 else { return nil }
                return tabled(table, at.at, &b)
            }
        }
        guard let a = bare(v, &b), a.slots > 1, let at = bare(k, &b), at.slots == 1 else { return nil }
        let to = b.take(1)
        b.code.append(.component(to, a.at, at.at, a.slots))
        return (to, 1)
    }

    private func tabled(_ table: Bare.Table, _ k: Int, _ b: inout BareBuilder) -> (at: Int, slots: Int) {
        let to = b.take(table.stride)
        b.tables.append(table)
        b.code.append(.table(to, b.tables.count - 1, k))
        return (to, table.stride)
    }

    /// Whether the `fn` `name` has been given a bare form for values of `kinds`, each 1, 2 or 3 slots: a reading
    /// a test takes.
    func hasBare(_ name: String, _ kinds: [Int]) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return (bares.known[BareKey(fn: Bingo.Symbol(name), signature: Bare.signature(kinds))] ?? nil) != nil
    }

    /// `a op c` by the kinds `Bingo.arithmetic` takes together.
    private func bareBinary(_ op: Arith, _ a: (at: Int, slots: Int), _ c: (at: Int, slots: Int), _ b: inout BareBuilder) -> (at: Int, slots: Int)? {
        if a.slots == 1, c.slots == 1 {
            let to = b.take(1)
            b.code.append(.arith(to, op, a.at, c.at))
            return (to, 1)
        }
        switch op {
        case .add, .subtract:
            guard a.slots == c.slots else { return nil }
            let to = b.take(a.slots)
            b.code.append(.points(to, a.at, c.at, a.slots, op == .subtract))
            return (to, a.slots)
        case .multiply:
            guard a.slots == 1 || c.slots == 1 else { return nil }
            let point = a.slots == 1 ? c : a, number = a.slots == 1 ? a : c
            let to = b.take(point.slots)
            b.code.append(.scale(to, point.at, number.at, point.slots, false))
            return (to, point.slots)
        case .divide:
            guard c.slots == 1 else { return nil }
            let to = b.take(a.slots)
            b.code.append(.scale(to, a.at, c.at, a.slots, true))
            return (to, a.slots)
        }
    }

    /// `args` compiled in order and set in consecutive slots: the first slot, each value's slots, and their sum.
    private func bareValues(_ args: [Bingo.Expression], _ b: inout BareBuilder) -> (from: Int, kinds: [Int], slots: Int)? {
        var found: [(at: Int, slots: Int)] = []
        for a in args {
            guard let r = bare(a, &b) else { return nil }
            found.append(r)
        }
        let from = b.width
        for r in found { b.code.append(.move(b.take(r.slots), r.at, r.slots)) }
        return (from, found.map(\.slots), b.width - from)
    }

    /// A call, as `call` makes it: a file's own `fn` is its bare form for the kinds it is given; `ease`; a built-in
    /// on its numeric body where its values are of the kinds that body takes; a list function over a list fixed
    /// for the program. Anything else has no bare form.
    private func bareCall(_ callee: Bingo.Callee, _ args: [Bingo.Expression], _ b: inout BareBuilder) -> (at: Int, slots: Int)? {
        if case .reader = callee.kind { return nil }
        if let fn = program.functionIndex[callee.symbol] {
            guard args.count == fn.params.count, let values = bareValues(args, &b), let form = bareRoutine(callee.symbol, values.kinds) else { return nil }
            if keptFns.contains(callee.symbol) || form.reachesKept { b.reachesKept = true }
            let to = b.take(form.resultSlots)
            b.callees.append(form)
            b.code.append(.call(to, b.callees.count - 1, values.from, values.slots))
            b.code.append(.finite(to, form.resultSlots))
            return (to, form.resultSlots)
        }
        switch callee.kind {
        case .list:
            switch listFound(callee.name, args, slots: b.slots, params: b.params.count) {
            case nil:
                return nil
            case .constant(let v):
                return b.constant(v)
            case .items(let values):
                guard let table = Bare.Table(Bingo.List(values)), let k = bare(args[1], &b), k.slots == 1 else { return nil }
                let r = tabled(table, k.at, &b)
                b.code.append(.finite(r.at, r.slots))
                return r
            }
        case .ease:
            guard args.count == 2, case .quoted(let name) = args[0].kind, let curve = Curve.named(name) else { return nil }
            guard let a = bare(args[1], &b), a.slots == 1 else { return nil }
            let to = b.take(1)
            b.curves.append(curve)
            b.code.append(.ease(to, b.curves.count - 1, a.at))
            b.code.append(.finite(to, 1))
            return (to, 1)
        case .builtIn:
            guard let native = Native.byName[callee.name], let values = bareValues(args, &b), let gives = Bare.gives(native, values.kinds) else { return nil }
            let to = b.take(gives.slots)
            b.code.append(.native(to, native, values.from, args.count, gives.point))
            b.code.append(.finite(to, gives.slots))
            return (to, gives.slots)
        default:
            return nil
        }
    }
}

extension Bingo.Compiled.Bare {
    typealias Native = Bingo.Compiled.Native

    /// What a built-in's numeric body gives for values of `kinds`, as slots, and the slots of the points among
    /// them; nil where the body does not take them, and the built-in is the `Value` routine's to call.
    static func gives(_ native: Native, _ kinds: [Int]) -> (slots: Int, point: Int)? {
        let numbers = kinds.allSatisfy { $0 == 1 }
        switch native {
        case .sin, .cos, .abs, .round, .floor, .ceil, .fract, .exp, .sign, .turn, .sqrt:
            return kinds == [1] ? (1, 1) : nil
        case .min, .max:
            return kinds.count >= 2 && numbers ? (1, 1) : nil
        case .clamp, .pulse, .smooth:
            return kinds.count == 3 && numbers ? (1, 1) : nil
        case .remap:
            return kinds.count == 5 && numbers ? (1, 1) : nil
        case .pow, .mod, .gauss:
            return kinds.count == 2 && numbers ? (1, 1) : nil
        case .superellipse:
            return kinds.count == 4 && numbers ? (1, 1) : nil
        case .polar:
            return kinds == [1, 1] ? (2, 1) : nil
        case .mix:
            return kinds.count == 3 && kinds[0] == kinds[1] && kinds[2] == 1 ? (kinds[0], kinds[0]) : nil
        case .len, .x, .y:
            return kinds == [2] || kinds == [3] ? (1, kinds[0]) : nil
        case .z:
            return kinds == [3] ? (1, 3) : nil
        case .rotx, .roty, .rotz:
            return kinds == [3, 1] ? (3, 3) : nil
        case .project:
            return kinds == [3] || kinds == [3, 1] ? (2, 3) : nil
        case .dist, .dot:
            return kinds == [2, 2] || kinds == [3, 3] ? (1, kinds[0]) : nil
        case .angle:
            return kinds == [2] ? (1, 2) : nil
        case .unit:
            return kinds == [2] || kinds == [3] ? (kinds[0], kinds[0]) : nil
        case .cross:
            return kinds == [3, 3] ? (3, 3) : nil
        }
    }

    /// A built-in on its numeric body, as `Row.native` calls it: its values at `a`, `count` of them, points of
    /// `d` slots, its value written at `to`. False where the body would refuse them.
    static func native(_ native: Native, _ a: UnsafeMutablePointer<Double>, _ count: Int, _ d: Int, _ to: UnsafeMutablePointer<Double>) -> Bool {
        switch native {
        case .sin: to[0] = Bingo.sine(a[0])
        case .cos: to[0] = Bingo.cosine(a[0])
        case .abs: to[0] = Bingo.absolute(a[0])
        case .round: to[0] = Bingo.nearest(a[0])
        case .floor: to[0] = Bingo.below(a[0])
        case .ceil: to[0] = Bingo.above(a[0])
        case .fract: to[0] = Bingo.fraction(a[0])
        case .exp: to[0] = Bingo.exponential(a[0])
        case .sign: to[0] = Bingo.signum(a[0])
        case .turn: to[0] = Bingo.turned(a[0])
        case .sqrt:
            guard a[0] >= 0 else { return false }
            to[0] = Bingo.root(a[0])
        case .min, .max:
            var m = a[0]
            for k in 1..<count { m = native == .min ? Bingo.least(m, a[k]) : Bingo.greatest(m, a[k]) }
            to[0] = m
        case .clamp: to[0] = Bingo.clamped(a[0], a[1], a[2])
        case .remap:
            guard a[1] != a[2] else { return false }
            to[0] = Bingo.remapped(a[0], a[1], a[2], a[3], a[4])
        case .pulse:
            guard a[2] >= 0 else { return false }
            to[0] = Bingo.pulsed(a[0], a[1], a[2])
        case .smooth: to[0] = Bingo.smoothstep(a[0], a[1], a[2])
        case .pow: to[0] = Bingo.power(a[0], a[1])
        case .mod:
            guard a[1] != 0 else { return false }
            to[0] = Bingo.modulo(a[0], a[1])
        case .gauss:
            guard a[1] != 0 else { return false }
            to[0] = Bingo.gaussian(a[0], a[1])
        case .superellipse:
            guard a[1] > 0, a[2] > 0, a[3] > 0 else { return false }
            to[0] = Bingo.superellipse(a[0], a[1], a[2], a[3])
        case .polar:
            let p = Bingo.polarPoint(a[0], a[1])
            to[0] = p.x; to[1] = p.y
        case .mix:
            let f = a[2 * d]
            for k in 0..<d { to[k] = a[k] + (a[d + k] - a[k]) * f }
        case .len: to[0] = d == 2 ? Bingo.len2(a[0], a[1]) : Bingo.len3(a[0], a[1], a[2])
        case .x: to[0] = a[0]
        case .y: to[0] = a[1]
        case .z: to[0] = a[2]
        case .rotx, .roty, .rotz:
            let p = native == .rotx ? Bingo.rotatedX(a[0], a[1], a[2], a[3]) : native == .roty ? Bingo.rotatedY(a[0], a[1], a[2], a[3]) : Bingo.rotatedZ(a[0], a[1], a[2], a[3])
            to[0] = p.x; to[1] = p.y; to[2] = p.z
        case .project:
            let p = Bingo.projected(a[0], a[1], a[2], lift: count == 2 ? a[3] : nil)
            to[0] = p.x; to[1] = p.y
        case .dist: to[0] = d == 2 ? Bingo.dist2(a[0], a[1], a[2], a[3]) : Bingo.dist3(a[0], a[1], a[2], a[3], a[4], a[5])
        case .dot: to[0] = d == 2 ? Bingo.dot2(a[0], a[1], a[2], a[3]) : Bingo.dot3(a[0], a[1], a[2], a[3], a[4], a[5])
        case .angle: to[0] = Bingo.direction(a[0], a[1])
        case .unit:
            if d == 2 {
                let u = Bingo.unit2(a[0], a[1])
                to[0] = u.x; to[1] = u.y
            } else {
                let u = Bingo.unit3(a[0], a[1], a[2])
                to[0] = u.x; to[1] = u.y; to[2] = u.z
            }
        case .cross:
            let c = Bingo.cross3(a[0], a[1], a[2], a[3], a[4], a[5])
            to[0] = c.x; to[1] = c.y; to[2] = c.z
        }
        return true
    }

    /// `r` run on the slots at `s`, its values in its first: false where it fails, and the `Value` routine is run.
    /// `calls` counts the forms it calls, for the profile.
    static func exec(_ r: Bingo.Compiled.Bare, _ s: UnsafeMutablePointer<Double>, _ each: (i: Double, n: Double)?, _ calls: inout Int) -> Bool {
        let code = r.code, end = r.count
        var pc = 0
        // Turns left before the load's stop is read again (`LoadStop.interval`), counted down so a turn pays no conversion.
        var untilStop = LoadStop.interval
        while pc < end {
            switch code[pc] {
            case .number(let to, let d):
                s[to] = d
            case .each(let to, let isN):
                guard let each else { return false }
                s[to] = isN ? each.n : each.i
            case .move(let to, let from, let n):
                for k in 0..<n { s[to + k] = s[from + k] }
            case .negate(let to, let a, let n):
                for k in 0..<n { s[to + k] = -s[a + k] }
            case .arith(let to, let op, let a, let c):
                let x = s[a], y = s[c], v: Double
                switch op {
                case .add: v = x + y
                case .subtract: v = x - y
                case .multiply: v = x * y
                case .divide: v = x / y
                }
                guard v.isFinite else { return false }
                s[to] = v
            case .points(let to, let a, let c, let n, let minus):
                for k in 0..<n {
                    let v = minus ? s[a + k] - s[c + k] : s[a + k] + s[c + k]
                    guard v.isFinite else { return false }
                    s[to + k] = v
                }
            case .scale(let to, let p, let c, let n, let over):
                let f = s[c]
                for k in 0..<n {
                    let v = over ? s[p + k] / f : s[p + k] * f
                    guard v.isFinite else { return false }
                    s[to + k] = v
                }
            case .compare(let to, let op, let a, let c):
                let x = s[a], y = s[c], yes: Bool
                switch op {
                case .less: yes = x < y
                case .lessOrEqual: yes = x <= y
                case .greater: yes = x > y
                case .greaterOrEqual: yes = x >= y
                case .equal: yes = x == y
                case .notEqual: yes = x != y
                }
                s[to] = yes ? 1 : 0
            case .component(let to, let p, let k, let n):
                let at = s[k]
                guard at >= 0, at == at.rounded(), at < Double(n) else { return false }
                s[to] = s[p + Int(at)]
            case .table(let to, let k, let a):
                let table = r.tableRefs[k], at = s[a]
                guard at >= 0, at == at.rounded(), at < Double(table.count) else { return false }
                let from = table.base + Int(at) * table.stride
                for j in 0..<table.stride { s[to + j] = from[j] }
            case .jumpIfZero(let c, let target):
                if s[c] == 0 {
                    pc = target
                    continue
                }
            case .jump(let target):
                pc = target
                continue
            case .native(let to, let native, let from, let count, let d):
                guard Bingo.Compiled.Bare.native(native, s + from, count, d, s + to) else { return false }
            case .call(let to, let k, let from, let n):
                let callee = r.calleeRefs[k].takeUnretainedValue(), top = s + r.width
                for j in 0..<n { top[j] = s[from + j] }
                calls &+= 1
                guard exec(callee, top, each, &calls) else { return false }
                for j in 0..<callee.resultSlots { s[to + j] = top[callee.result + j] }
            case .ease(let to, let k, let a):
                s[to] = r.curves[k].value(s[a])
            case .loopCount(let c):
                let d = s[c]
                guard d >= 0, d <= Bingo.totalLimit, d == d.rounded() else { return false }
            case .loopStart(let k):
                s[k] = 0
            case .loopTest(let k, let c, let target):
                if s[k] >= s[c] {
                    pc = target
                    continue
                }
            case .loopNext(let k, let target):
                s[k] = s[k] + 1
                // A stopped load yields to the `Value` routine, and through it to the tree, which throws its stop.
                untilStop &-= 1
                if untilStop == 0 {
                    if LoadStop.stopping { return false }
                    untilStop = LoadStop.interval
                }
                pc = target
                continue
            case .sumStart(let acc):
                s[acc] = 0
            case .sumAdd(let acc, let v, let n, let k):
                // The first term stands as it is, as the `Value` routine's total starts from it.
                if s[k] == 0 {
                    for j in 0..<n { s[acc + j] = s[v + j] }
                } else {
                    for j in 0..<n { s[acc + j] = s[acc + j] + s[v + j] }
                }
            case .sumEnd(let acc, let c, let n):
                // A sum of no terms is the number 0, which a sum of points is not proved to be.
                if s[c] == 0 {
                    guard n == 1 else { return false }
                    s[acc] = 0
                }
                for j in 0..<n { guard s[acc + j].isFinite else { return false } }
            case .finite(let at, let n):
                for j in 0..<n { guard s[at + j].isFinite else { return false } }
            }
            pc += 1
        }
        return true
    }
}

extension Bingo.Compiled.Row {
    /// `callee`, a `fn`'s routine, run in its bare form on the `count` values from register `from`, its value put
    /// in register `to`: false where it has no bare form for those values or the form fails, and the routine is
    /// run on the registers as before. A form that calls a `fn` whose answers are kept is not run where they are
    /// read and kept, so the table holds what it held.
    func bare<H: FlatHost>(_ callee: Bingo.Compiled.Routine, from: Int, count: Int, to: Int, _ kept: H) -> Bool {
        guard let symbol = callee.symbol, count <= 32 else { return false }
        guard let signature = signature(from: from, count: count), let form = compiled.bare(callee, symbol, signature, count: count) else { return false }
        return run(form, from: from, count: count, to: to, kept)
    }

    /// `routine`, a `sum`'s met on the tree walk (`Compiled.loopRoutine`), run in its bare form on its locals and
    /// count, the `count` values from register 0, its value put in its result register: false where it has none for
    /// those values or the form fails, and the routine is run on the registers.
    func bareLoop<H: FlatHost>(_ routine: Bingo.Compiled.Routine, slot: Int, body: Bingo.Expression, count: Int, _ kept: H) -> Bool {
        guard count <= 32, let signature = signature(from: 0, count: count),
              let form = compiled.bareLoop(routine, slot: slot, body: body, signature, count: count) else { return false }
        return run(form, from: 0, count: count, to: routine.result, kept)
    }

    /// The kinds of the `count` values from register `from`, two bits a value; nil where one is no number or point.
    private func signature(from: Int, count: Int) -> UInt64? {
        var signature: UInt64 = 0
        for j in 0..<count {
            switch registers[from + j] {
            case .number: signature = signature << 2 | 1
            case .point: signature = signature << 2 | 2
            case .point3: signature = signature << 2 | 3
            default: return nil
            }
        }
        return signature
    }

    /// `form` run on the `count` values from register `from`, its value put in register `to`.
    private func run<H: FlatHost>(_ form: Bingo.Compiled.Bare, from: Int, count: Int, to: Int, _ kept: H) -> Bool {
        if form.reachesKept, kept.keepsAnswers { return false }
        if form.need > slotCapacity {
            slots.deallocate()
            slotCapacity = Swift.max(form.need, slotCapacity * 2)
            slots = .allocate(capacity: slotCapacity)
            slots.initialize(repeating: 0, count: slotCapacity)
        }
        let s = slots
        var at = 0
        for j in 0..<count {
            switch registers[from + j] {
            case .number(let d): s[at] = d; at += 1
            case .point(let x, let y): s[at] = x; s[at + 1] = y; at += 2
            case .point3(let x, let y, let z): s[at] = x; s[at + 1] = y; s[at + 2] = z; at += 3
            default: return false
            }
        }
        let each = kept.flatEach.map { (i: Double($0.i), n: Double($0.n)) }
        var made = 1
        let ok = Bingo.Compiled.Bare.exec(form, s, each, &made)
        calls &+= made
        guard ok else { return false }
        let r = s + form.result
        switch form.resultSlots {
        case 1:
            guard r[0].isFinite else { return false }
            registers[to] = .number(r[0])
        case 2:
            guard r[0].isFinite, r[1].isFinite else { return false }
            registers[to] = .point(r[0], r[1])
        default:
            guard r[0].isFinite, r[1].isFinite, r[2].isFinite else { return false }
            registers[to] = .point3(r[0], r[1], r[2])
        }
        return true
    }
}
