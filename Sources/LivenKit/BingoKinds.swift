import Foundation
import LivenEngine

extension Bingo {
    /// The kind of a value, as a formula's kind is fixed when the movie is read: a number, a point, a point in depth,
    /// a word, a turn, a transform, or a list of a fixed shape, each of its places a kind of its own, so a 2×2 matrix
    /// is a list of two lists of two numbers. Every kind but a word, and a list that holds one, has a fixed width in
    /// doubles (`width`), which is what a formula run bare over doubles needs of it.
    indirect enum Kind: Hashable, CustomStringConvertible {
        case number, point, point3, word, turn, transform
        case list([Kind])

        /// The kind `v` is.
        static func of(_ v: Value) -> Kind {
            switch v {
            case .number: return .number
            case .point: return .point
            case .point3: return .point3
            case .word: return .word
            case .turn: return .turn
            case .transform: return .transform
            case .list(let parts): return .list(parts.map(Kind.of))
            }
        }

        /// How many doubles a value of this kind takes: a turn its quaternion's four and a transform its matrix's
        /// sixteen. Nil for a word and a list that holds one.
        var width: Int? {
            switch self {
            case .number: return 1
            case .point: return 2
            case .point3: return 3
            case .turn: return 4
            case .transform: return 16
            case .word: return nil
            case .list(let parts):
                var total = 0
                for p in parts {
                    guard let w = p.width else { return nil }
                    total += w
                }
                return total
            }
        }

        /// The kind's one shape for all its places, where a list's places are all of one kind.
        var element: Kind? {
            guard case .list(let parts) = self, let first = parts.first, parts.allSatisfy({ $0 == first }) else { return nil }
            return first
        }

        public var description: String {
            switch self {
            case .number: return "a number"
            case .point: return "a point"
            case .point3: return "a point in depth"
            case .word: return "a word"
            case .turn: return "a turn"
            case .transform: return "a transform"
            case .list(let parts):
                if let e = element { return "a list of \(parts.count) of \(e)" }
                return "a list of [" + parts.map(\.description).joined(separator: ", ") + "]"
            }
        }

        /// A value of this kind for the `place`th value of a call: the numbers differ by place, and none is 0 or 1,
        /// so a built-in asked what it gives of them gives its kind rather than a refusal of its range.
        func sample(_ place: Int) -> Value {
            let numbers: [Double] = [0.7, 1.3, 2.1, 0.45, 3.7, 5.3, 0.27, 7.1]
            let d = numbers[place % numbers.count]
            switch self {
            case .number: return .number(d)
            case .point: return .point(d, d + 0.6)
            case .point3: return .point3(d, d + 0.6, d + 1.1)
            case .word: return .word("#808080")
            case .turn: return .turn(Turn3.x(17 + d) * Turn3.y(23))
            case .transform: return .transform(Transform3(turn: Turn3.z(29 + d), move: Direction3(d, 2, 3)))
            case .list(let parts): return .list(List(parts.enumerated().map { $1.sample(place + $0) }))
            }
        }
    }

    /// The kind of every expression of a formula, read off how it is written and what its names are bound to when the
    /// movie is read, working nothing out but a built-in or an operator on sample values of the kinds it is given
    /// (`Kind.sample`), so the kind it finds is the kind the evaluator gives. A formula whose every expression has a
    /// kind is typed; one with an expression that has none, a list of a length worked out in each frame, an `if`
    /// whose branches differ, a name that is not one here, a call the evaluator would refuse, is not, and runs on the
    /// tree as it does today (`Scene.untypedFormulas`).
    struct KindReading {
        let scope: Scope
        /// The kind of `pose` in the formula, nil where it has none.
        let pose: Kind?
        /// The kind of a param its use moves in time, by its hole.
        let param: (Symbol) -> Kind?
        /// The kinds of its scope's `let`s and `fn` calls, shared by every reading of one scope under one `pose`
        /// kind and one use's moving params, so a block's definitions are read once for all its formulas.
        let memo: Memo
        private var active: Set<Symbol> = []
        /// The answers of built-ins by name and argument kinds, shared by every reading of one walk.
        let builtIns: BuiltIns

        /// A `let`'s kind by name and a `fn` call's by the function and its arguments' kinds.
        final class Memo {
            struct Call: Hashable {
                let fn: Symbol
                let kinds: [Kind]
            }
            var lets: [Symbol: Kind?] = [:]
            var calls: [Call: Kind?] = [:]
            init() {}
        }

        /// A built-in's kind for the kinds of its arguments, worked out once on samples and kept for a walk.
        final class BuiltIns {
            struct Key: Hashable {
                let name: String
                let kinds: [Kind]
            }
            var answers: [Key: Kind?] = [:]
            init() {}
        }

        init(scope: Scope, pose: Kind?, param: @escaping (Symbol) -> Kind? = { _ in nil }, memo: Memo = Memo(), builtIns: BuiltIns = BuiltIns()) {
            self.scope = scope
            self.pose = pose
            self.param = param
            self.memo = memo
            self.builtIns = builtIns
        }

        /// The kind `e` gives with its locals of `locals`' kinds, by slot; nil where it or any expression in it has none.
        mutating func kind(_ e: Expression, _ locals: [Kind?] = []) -> Kind? {
            if Cores.stackLow() { return nil }
            switch e.kind {
            case .number: return .number
            case .quoted: return .word
            case .name(let s): return name(s)
            case .local(let slot, let s):
                if slot < locals.count, let k = locals[slot] { return k }
                return name(s)
            case .reserved(let r): return reserved(r)
            case .point(let x, let y):
                guard let a = kind(x, locals), let b = kind(y, locals) else { return nil }
                return a == .number && b == .number ? .point : .list([a, b])
            case .list(let parts):
                var out: [Kind] = []
                out.reserveCapacity(parts.count)
                for p in parts {
                    guard let k = kind(p, locals) else { return nil }
                    out.append(k)
                }
                return out.count == 3 && out.allSatisfy({ $0 == .number }) ? .point3 : .list(out)
            case .index(let v, let k):
                guard let whole = kind(v, locals), kind(k, locals) == .number else { return nil }
                switch whole {
                case .point, .point3: return .number
                case .list(let parts):
                    if case .number(let d) = k.kind { return d >= 0 && d == d.rounded() && Int(d) < parts.count ? parts[Int(d)] : nil }
                    return whole.element
                default: return nil
                }
            case .negate(let a):
                guard let k = kind(a, locals) else { return nil }
                return [.number, .point, .point3].contains(k) ? k : nil
            case .chain(let first, let links):
                guard var v = kind(first, locals) else { return nil }
                for link in links {
                    guard let b = kind(link.operand, locals),
                          let worked = try? Bingo.arithmetic(link.op, v.sample(0), b.sample(1), at: link.offset) else { return nil }
                    v = Kind.of(worked)
                }
                return v
            case .compare(_, let a, let b):
                guard let l = kind(a, locals), let r = kind(b, locals) else { return nil }
                switch (l, r) {
                case (.number, .number), (.word, .word): return .number
                default: return nil
                }
            case .choose(let c, let a, let b):
                guard kind(c, locals) == .number, let x = kind(a, locals), let y = kind(b, locals), x == y else { return nil }
                return x
            case .call(let callee, let args): return call(callee, args, locals)
            case .total(_, let slot, let count, let body):
                guard kind(count, locals) == .number, let k = kind(body, bound(locals, slot)) else { return nil }
                return [.number, .point, .point3].contains(k) ? k : nil
            case .gather(_, let slot, let count, let body):
                // A list's shape is fixed only where its count is.
                guard let n = fixedCount(count), let k = kind(body, bound(locals, slot)) else { return nil }
                return n == 3 && k == .number ? .point3 : .list(Array(repeating: k, count: n))
            case .moment(_, let when, let body):
                guard kind(when, locals) == .number else { return nil }
                return kind(body, locals)
            }
        }

        /// `locals` with a `sum`'s or a `list`'s index, a number, at `slot`.
        private func bound(_ locals: [Kind?], _ slot: Int) -> [Kind?] {
            var out = locals
            if out.count <= slot { out += Array(repeating: nil, count: slot + 1 - out.count) }
            out[slot] = .number
            return out
        }

        /// A count fixed when the movie is read: a number written, a beat, or a kept `let`.
        private func fixedCount(_ e: Expression) -> Int? {
            var d: Double?
            switch e.kind {
            case .number(let x): d = x
            case .name(let s):
                if case .number(let x)? = scope.keptValues?.index[s] { d = x } else if scope.program.letIndex[s] == nil { d = scope.beatIndex[s] }
            default: break
            }
            guard let d, d >= 0, d == d.rounded(), d < 1_000_000 else { return nil }
            return Int(d)
        }

        /// A free name, read in the evaluator's order (`Context.name`).
        private mutating func name(_ s: Symbol) -> Kind? {
            if scope.lists[s.text] != nil, scope.program.letIndex[s] == nil { return nil }
            if s.hole { return param(s) }
            if let l = scope.program.letIndex[s] {
                if let v = scope.keptValues?.index[s] { return Kind.of(v) }
                if let known = memo.lets[s] { return known }
                guard !active.contains(s) else { return nil }
                active.insert(s)
                let k = kind(l.body)
                active.remove(s)
                memo.lets[s] = k
                return k
            }
            if scope.beatIndex[s] != nil { return .number }
            if s == .place { return .point }
            if s == .travel { return .number }
            return nil
        }

        private func reserved(_ r: Reserved) -> Kind? {
            if scope.beatIndex[r.symbol] != nil, r != .t, r != .pose { return .number }
            switch r {
            case .t, .i, .n, .pi, .frameW, .frameH, .lightAmount, .lightShine: return .number
            case .pose: return pose
            case .lightFrom: return .point3
            case .lightSky: return .word
            }
        }

        private mutating func call(_ callee: Callee, _ args: [Expression], _ locals: [Kind?]) -> Kind? {
            switch callee.kind {
            case .reader: return callee.name == "at" || callee.name == "size" ? .point : .number
            case .joint:
                switch callee.name {
                case "joint_seen": return .point
                case "joint_turn": return .turn
                case "joint_frame": return .transform
                default: return .point3
                }
            default: break
            }
            if let fn = scope.program.functionIndex[callee.symbol] {
                guard args.count == fn.params.count, !active.contains(callee.symbol) else { return nil }
                var kinds: [Kind] = []
                for a in args {
                    guard let k = kind(a, locals) else { return nil }
                    kinds.append(k)
                }
                let key = Memo.Call(fn: callee.symbol, kinds: kinds)
                if let known = memo.calls[key] { return known }
                active.insert(callee.symbol)
                let k = kind(fn.body, kinds)
                active.remove(callee.symbol)
                memo.calls[key] = k
                return k
            }
            switch callee.kind {
            case .list: return listCall(callee.name, args, locals)
            case .outline: return callee.name == "along" ? .point : .number
            case .ease, .shotLength, .material, .jaunt, .tripTime, .pair: return .number
            case .format: return .word
            case .hang: return .point
            case .vel:
                switch callee.name {
                case "vel", "accel", "carry": return .point
                case "world_vel": return .point3
                case "impact": return .list([.number, .number, .point])
                default: return .number
                }
            case .route: return callee.name == "route_at" ? .point3 : .number
            case .builtIn(let f):
                var kinds: [Kind] = []
                for a in args {
                    guard let k = kind(a, locals) else { return nil }
                    kinds.append(k)
                }
                let key = BuiltIns.Key(name: callee.name, kinds: kinds)
                if let known = builtIns.answers[key] { return known }
                let values = kinds.enumerated().map { $1.sample($0) }
                let k = (try? f.apply(values, scope)).map(Kind.of)
                builtIns.answers[key] = k
                return k
            case .sum, .unknown, .reader, .joint: return nil
            }
        }

        /// A list function's kind: `count`, `total`, `most` and `least` give a number of a list read by its name or
        /// worked out, and `item` an item of a data list of numbers or points read by its name.
        private mutating func listCall(_ f: String, _ args: [Expression], _ locals: [Kind?]) -> Kind? {
            if f == "column" { return nil }
            let want = f == "item" ? 2 : 1
            guard args.count == want else { return nil }
            if let list = dataList(args[0]) {
                guard f == "item" else { return .number }
                guard kind(args[1], locals) == .number else { return nil }
                switch list.kind {
                case .numbers?: return .number
                case .points?: return .point
                default: return nil
                }
            }
            guard f != "item", let k = kind(args[0], locals) else { return nil }
            switch k {
            case .point, .point3: return .number
            case .list(let parts): return parts.allSatisfy({ $0 == .number }) ? .number : nil
            default: return nil
            }
        }

        /// The data list `e` names, through the `let`s that name it, as the evaluator reads one (`Context.list`).
        private func dataList(_ e: Expression, depth: Int = 0) -> DataList? {
            guard depth < 64 else { return nil }
            switch e.kind {
            case .name(let s), .local(_, let s):
                if let l = scope.program.letIndex[s] { return dataList(l.body, depth: depth + 1) }
                return scope.lists[s.text]
            case .call(let c, _) where c.symbol == .column && scope.program.functionIndex[.column] == nil:
                return nil
            default:
                return nil
            }
        }
    }
}

extension Scene {
    /// A `frame` formula and the kind it gives, nil where it cannot be typed.
    struct FormulaKind {
        let path: String
        let text: String
        let kind: Bingo.Kind?
    }

    /// Every link of every thing's `frame` chains with its kind, fixed when the movie is read:
    /// its `pose` the kind the link before gives, the first link's the acts' value's at the movie's start,
    /// and a moving param's the kind of its value there. A formula held by many things is read once for each `pose`
    /// kind it is given, and once a use where it reads a param its use moves, since only those may change its kind.
    /// A formula that reads nothing and was worked out where it was read (`Kept.folded`) has one value, and its kind
    /// is that value's: it is never read, which was most of the walk's time on a movie of many such formulas, and
    /// never noted, since it never reaches the sweep to be worked out the slow way.
    func formulaKinds() -> [FormulaKind] {
        struct Seen: Hashable {
            let id: Int
            let pose: Bingo.Kind?
            let use: Int?
        }
        struct Shared: Hashable {
            let scope: ObjectIdentifier
            let pose: Bingo.Kind?
            let use: Int?
        }
        var out: [FormulaKind] = []
        var seen: [Seen: Bingo.Kind?] = [:]
        var memos: [Shared: Bingo.KindReading.Memo] = [:]
        let builtIns = Bingo.KindReading.BuiltIns()
        func visit(_ a: Actor) {
            guard !a.frame.isEmpty else { return }
            for key in a.frame.keys.sorted() {
                guard let chain = a.frame[key] else { continue }
                var pose: Bingo.Kind? = restingKind(a, key: key)
                let use = a.paramUse
                for kept in chain {
                    let key = Seen(id: kept.id, pose: pose, use: kept.params.isEmpty ? nil : use)
                    if let known = seen[key] {
                        out.append(FormulaKind(path: kept.path, text: kept.text, kind: known))
                        pose = known
                        continue
                    }
                    if keepsFrames, let folded = kept.folded {
                        let k = Bingo.Kind.of(folded)
                        seen[key] = k
                        out.append(FormulaKind(path: kept.path, text: kept.text, kind: k))
                        pose = k
                        continue
                    }
                    let scope = kept.scope
                    let moving = !scope.liveParams.isEmpty
                    let token = scope.keptToken.map { ObjectIdentifier($0) } ?? ObjectIdentifier(kept.held)
                    let shared = Shared(scope: token, pose: pose, use: moving ? use : nil)
                    let memo = memos[shared] ?? Bingo.KindReading.Memo()
                    memos[shared] = memo
                    var reading: Bingo.KindReading
                    if moving, let use {
                        reading = Bingo.KindReading(scope: scope, pose: pose, param: { [self] s in
                            (try? self.paramValue(use: use, symbol: s, at: 0, strict: false)).map(Bingo.Kind.of)
                        }, memo: memo, builtIns: builtIns)
                    } else {
                        reading = Bingo.KindReading(scope: scope, pose: pose, memo: memo, builtIns: builtIns)
                    }
                    let k = reading.kind(kept.expression)
                    seen[key] = k
                    out.append(FormulaKind(path: kept.path, text: kept.text, kind: k))
                    pose = k
                }
            }
        }
        for a in groups { visit(a) }
        for a in actors { visit(a) }
        return out
    }

    /// The kind of what `a`'s acts give `key`, the first link's `pose`: the key's own where the table gives it one
    /// kind, and otherwise the kind of the value read at the movie's start.
    func restingKind(_ a: Actor, key: String) -> Bingo.Kind? {
        if let slot = Scene.frameKeys.firstIndex(of: key) {
            switch Scene.frameKeyTable[slot].value {
            case .number: return .number
            case .point: return .point
            case .word: return .word
            default: break
            }
        }
        return Bingo.Kind.of(actsValue(a, key: key, at: 0))
    }

    /// The `frame` formulas that cannot be typed, each once by its place and text, which run on the tree as before
    /// and which `liven check` notes.
    var untypedFormulas: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for f in formulaKinds() where f.kind == nil {
            let line = "`\(f.path)` is `\(f.text)`"
            if seen.insert(line).inserted { out.append(line) }
        }
        return out
    }
}
