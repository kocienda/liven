import Foundation

extension Bingo.Program {
    /// The names a `let` must not read to be kept: what a step formula, an `each` or a frame gives a scope beside the
    /// file's `let`s, any of which stands in for a `let` of that name where it is given.
    static let unkeptNames: Set<String> = Physics.stepNames.union(["t", "pose", "i", "n"])

    /// The names of the `let`s whose value cannot differ between two reads in one scope: each reads, itself and
    /// through every `let` it reads and `fn` it calls, nothing but its `fn`s' parameters and `sum`s' indices, other
    /// such `let`s, the beats in `beats`, `pi`, and the frame's size where `frame` says the scope has one; and calls
    /// no reader, no moment and none of `spread`, `stagger` and `grid`, which read the copy. A list function it may
    /// call, of a list read by its name: a scope's lists are fixed when it is made, as its beats are. Each name comes
    /// after every kept `let` its body reads, so they can be worked out in order.
    func keepable(beats: Set<String>, frame: Bool) -> [String] {
        keepableWalk(beats: beats, frame: frame, time: false).lets
    }

    /// The `fn`s whose value for the same numbers cannot differ between two calls in one scope, each reading what a
    /// kept `let` may, and each large enough, itself and through the `fn`s it calls, that keeping an answer costs
    /// less than working it out again (`callWeight` nodes or more): a call of one with numbers is worked out once
    /// for the scopes that share a kept table (`KeptToken.call`).
    func keepableFunctions(beats: Set<String>, frame: Bool) -> Set<String> {
        let kept = keepableWalk(beats: beats, frame: frame, time: false).fns
        var sizes: [String: Int] = [:]
        var busy: Set<String> = []
        func size(fn name: String) -> Int {
            if let s = sizes[name] { return s }
            guard let f = functions[name], !busy.contains(name) else { return 0 }
            busy.insert(name)
            let s = size(f.body)
            busy.remove(name)
            sizes[name] = s
            return s
        }
        func size(_ e: Bingo.Expression) -> Int {
            switch e.kind {
            case .number, .quoted, .local, .reserved, .name: return 1
            case .call(let callee, let args):
                return min(100_000, 1 + size(fn: callee.name) + args.reduce(0) { $0 + size($1) })
            case .moment(_, let a, let b), .point(let a, let b), .binary(_, let a, let b), .compare(_, let a, let b), .index(let a, let b):
                return 1 + size(a) + size(b)
            case .total(_, _, let count, let body), .gather(_, _, let count, let body):
                // A `sum` runs its body once a term: counted as eight, since the count is a formula.
                return min(100_000, 1 + size(count) + 8 * size(body))
            case .list(let parts): return 1 + parts.reduce(0) { $0 + size($1) }
            case .negate(let a): return 1 + size(a)
            case .choose(let c, let a, let b): return 1 + size(c) + size(a) + size(b)
            }
        }
        return kept.filter { size(fn: $0) >= Self.callWeight }
    }

    /// The least size of a `fn`, in nodes of its tree with those of the `fn`s it calls, whose calls are kept.
    static let callWeight = 40

    /// The names of the `let`s that may be kept for a use for one moment (`FrameLets`): each reads what a kept `let`
    /// may, and may read `t` besides, itself or through what it reads. A `let` `keepable` names is not among them,
    /// since it is kept for the whole movie; `pose`, `place`, `i`, `n`, a step's names, every reader and moment, and
    /// `spread`, `stagger` and `grid` stay refused, each read where it is used.
    func frameKeepable(beats: Set<String>, frame: Bool) -> Set<String> {
        Set(keepableWalk(beats: beats, frame: frame, time: true).lets).subtracting(keepable(beats: beats, frame: frame))
    }

    /// `keepable`'s walk, admitting the bare name `t` where `time`.
    private func keepableWalk(beats: Set<String>, frame: Bool, time: Bool) -> (lets: [String], fns: Set<String>) {
        var order: [String] = []
        var lets: [String: Bool] = [:]
        var fns: [String: Bool] = [:]
        var busy: Set<String> = []

        func keeps(letNamed name: String) -> Bool {
            if let known = lets[name] { return known }
            guard let l = self.lets[name], !Self.unkeptNames.contains(name), !busy.contains("let " + name) else { return false }
            busy.insert("let " + name)
            let ok = keeps(l.body, bound: [])
            busy.remove("let " + name)
            lets[name] = ok
            if ok { order.append(name) }
            return ok
        }

        func keeps(fnNamed name: String) -> Bool {
            if let known = fns[name] { return known }
            guard let f = functions[name], !busy.contains("fn " + name) else { return false }
            busy.insert("fn " + name)
            let ok = keeps(f.body, bound: Set(f.params))
            busy.remove("fn " + name)
            fns[name] = ok
            return ok
        }

        /// Whether `e` is written as a list argument, which `Context.list(_:)` reads rather than works out: a name
        /// bound to no parameter that is no `let` of the program, a list's own, checked when it is worked out; a
        /// `let` whose body is a list argument; or `column(rows, 'field')` of a list argument.
        func listArgument(_ e: Bingo.Expression, bound: Set<String>) -> Bool {
            switch e.kind {
            case .name(let symbol), .local(_, let symbol):
                let s = symbol.text
                if bound.contains(s) || symbol.hole { return false }
                guard let l = self.lets[s] else { return true }
                guard !busy.contains("list " + s) else { return false }
                busy.insert("list " + s)
                defer { busy.remove("list " + s) }
                return listArgument(l.body, bound: [])
            case .call(let callee, let args):
                guard callee.name == "column", functions["column"] == nil, args.count == 2, case .quoted = args[1].kind else { return false }
                return listArgument(args[0], bound: bound)
            default:
                return false
            }
        }

        func keeps(_ e: Bingo.Expression, bound: Set<String>) -> Bool {
            switch e.kind {
            case .number, .quoted:
                return true
            case .local:
                // A `fn`'s parameter or a `sum`'s index: bound where it is read.
                return true
            case .reserved(let r):
                // No `let` takes such a name, so a bare `t` is the moment's time.
                return (time && r == .t) || beats.contains(r.text) || r == .pi || (frame && (r == .frameW || r == .frameH))
                    // A scope's light, its own or the manner's, is fixed for the load.
                    || r == .lightFrom || r == .lightAmount || r == .lightSky || r == .lightShine
            case .name(let symbol):
                let s = symbol.text
                if bound.contains(s) { return true }
                // A param a use moves in time is the frame's: never kept for the movie, kept for a moment as `t` is.
                if symbol.hole { return time }
                if self.lets[s] != nil { return keeps(letNamed: s) }
                return beats.contains(s)
            case .call(let callee, let args):
                let f = callee.name
                // A reader is reached before a file's `fn` of its name, as `Context.call` reaches it.
                if Bingo.readers.contains(f) || Bingo.jointReaders.contains(f) { return false }
                let fnKeeps: Bool
                if functions[f] != nil {
                    fnKeeps = keeps(fnNamed: f)
                } else if Bingo.listFunctions.contains(f) {
                    // A list is fixed for its scope, so what reads one keeps where its other values do; a list
                    // worked out keeps where its own formula does. `column` called for a value gives none.
                    guard f != "column", let first = args.first,
                          listArgument(first, bound: bound) || keeps(first, bound: bound) else { return false }
                    return args.dropFirst().allSatisfy { keeps($0, bound: bound) }
                } else if Bingo.outlineReaders.contains(f) || Bingo.pairReaders.contains(f) || Bingo.strikeReaders.contains(f) || ["vel", "world_vel", "stretch", "accel", "carry", "rolled", "hang", "spread", "stagger", "grid"].contains(f) {
                    return false
                } else {
                    fnKeeps = Bingo.functions[f] != nil
                }
                return fnKeeps && args.allSatisfy { keeps($0, bound: bound) }
            case .moment:
                return false
            case .total(let k, _, let count, let body), .gather(let k, _, let count, let body):
                return keeps(count, bound: bound) && keeps(body, bound: bound.union([k]))
            case .point(let a, let b), .binary(_, let a, let b), .compare(_, let a, let b):
                return keeps(a, bound: bound) && keeps(b, bound: bound)
            case .list(let parts):
                return parts.allSatisfy { keeps($0, bound: bound) }
            case .index(let v, let k):
                return keeps(v, bound: bound) && keeps(k, bound: bound)
            case .negate(let a):
                return keeps(a, bound: bound)
            case .choose(let c, let a, let b):
                return keeps(c, bound: bound) && keeps(a, bound: bound) && keeps(b, bound: bound)
            }
        }

        for name in self.lets.keys.sorted() { _ = keeps(letNamed: name) }
        for name in functions.keys.sorted() { _ = keeps(fnNamed: name) }
        return (order, Set(fns.filter(\.value).keys))
    }
}

extension Bingo.Scope {
    /// This scope with `kept` holding the value of each `let` `keepable` names, worked out once in order with no
    /// frame, no copy and no `missing`. A `let` that fails there is left out and worked out where it is read, so its
    /// refusal is the read's, in today's words. Where `flat`, the scope's flat program (`Bingo.Compiled`) is made
    /// first, from the program, beats, frame, lists and light alone, and each `let` is worked out through it, on the
    /// tree only where it yields; the values are the tree's either way.
    func keepingLets(flat: Bool = false) -> Bingo.Scope {
        var out = self
        var base = self
        base.now = nil
        base.each = nil
        base.missing = nil
        base.kept = [:]
        let names = program.keepable(beats: Set(beats.keys), frame: frame != nil)
        let frameNames = program.frameKeepable(beats: Set(beats.keys), frame: frame != nil)
        let frameLets = frameNames.isEmpty ? nil : FrameLets(names: Set(frameNames.map { Bingo.Symbol($0) }))
        let token = KeptToken(fns: Set(program.keepableFunctions(beats: Set(beats.keys), frame: frame != nil).map { Bingo.Symbol($0) }))
        var compiled: Bingo.Compiled? = nil
        if flat, !names.isEmpty {
            var shared = base
            shared.frameLets = frameLets
            compiled = token.compiling(shared)
        }
        var table: [Bingo.Symbol: Bingo.Value] = [:]
        for name in names {
            base.kept = table
            let symbol = Bingo.Symbol(name)
            if let compiled, let v = compiled.work(symbol, Bingo.Context.Held(base)) {
                table[symbol] = v
                compiled.keep(v, for: symbol)
                continue
            }
            var context = Bingo.Context(scope: base, active: [.init(fn: false, name: symbol)])
            if let v = try? context.value(program.lets[name]!.body) {
                table[symbol] = v
                compiled?.keep(v, for: symbol)
            }
        }
        if let compiled {
            base.kept = table
            compiled.seal(Bingo.Context.Held(base))
        }
        out.kept = table
        out.frameLets = frameLets
        out.keptToken = token
        return out
    }

    /// This scope with `kept` and `frameLets` set to `held`'s, which `keepingLets()` made for a scope of the same
    /// program, beats, frame, style and shots.
    func keeping(_ held: Bingo.Scope) -> Bingo.Scope {
        var out = self
        out.kept = held.kept
        out.frameLets = held.frameLets
        out.keptToken = held.keptToken
        return out
    }
}

/// The `let`s of a scope that are worked out once for each moment (`Program.frameKeepable`), and the token their
/// values are kept under in a pass (`FrameLetMemo`). Made by `Scope.keepingLets()` and carried by every copy of the
/// scope, so the formulas that read the same `let`s with the same inputs share one token, and no others do: a scope
/// whose program, beats, frame, style or shots are set again drops it (`Bingo.Scope`).
final class FrameLets {
    let names: Set<Bingo.Symbol>
    init(names: Set<Bingo.Symbol>) { self.names = names }
}
