import Foundation

extension Bingo.Program {
    /// The names a `let` must not read to be kept: what a step formula, an `each` or a frame gives a scope beside the
    /// file's `let`s, any of which stands in for a `let` of that name where it is given.
    static let unkeptNames: Set<String> = Physics.stepNames.union(["t", "pose", "i", "n"])

    /// The names of the `let`s whose value cannot differ between two reads in one scope: each reads, itself and
    /// through every `let` it reads and `fn` it calls, nothing but its `fn`s' parameters and `sum`s' indices, other
    /// such `let`s, the beats in `beats`, `pi`, and the frame's size where `frame` says the scope has one; and calls
    /// no reader, no list function, no moment and none of `spread`, `stagger` and `grid`, which read the copy. Each
    /// name comes after every kept `let` its body reads, so they can be worked out in order.
    func keepable(beats: Set<String>, frame: Bool) -> [String] {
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

        func keeps(_ e: Bingo.Expression, bound: Set<String>) -> Bool {
            switch e.kind {
            case .number, .quoted:
                return true
            case .name(let s):
                if bound.contains(s) { return true }
                if self.lets[s] != nil { return keeps(letNamed: s) }
                return beats.contains(s) || s == "pi" || (frame && (s == "frame_w" || s == "frame_h"))
            case .call(let f, let args):
                // A reader is reached before a file's `fn` of its name, as `Context.call` reaches it.
                if Bingo.readers.contains(f) { return false }
                let fnKeeps: Bool
                if functions[f] != nil {
                    fnKeeps = keeps(fnNamed: f)
                } else if Bingo.listFunctions.contains(f) || Bingo.outlineReaders.contains(f) || Bingo.pairReaders.contains(f)
                            || ["vel", "spread", "stagger", "grid"].contains(f) {
                    return false
                } else {
                    fnKeeps = Bingo.functions[f] != nil
                }
                return fnKeeps && args.allSatisfy { keeps($0, bound: bound) }
            case .moment:
                return false
            case .total(let k, let count, let body):
                return keeps(count, bound: bound) && keeps(body, bound: bound.union([k]))
            case .point(let a, let b), .binary(_, let a, let b), .compare(_, let a, let b):
                return keeps(a, bound: bound) && keeps(b, bound: bound)
            case .negate(let a):
                return keeps(a, bound: bound)
            case .choose(let c, let a, let b):
                return keeps(c, bound: bound) && keeps(a, bound: bound) && keeps(b, bound: bound)
            }
        }

        for name in self.lets.keys.sorted() { _ = keeps(letNamed: name) }
        return order
    }
}

extension Bingo.Scope {
    /// This scope with `kept` holding the value of each `let` `keepable` names, worked out once in order with no
    /// frame, no copy and no `missing`. A `let` that fails there is left out and worked out where it is read, so its
    /// refusal is the read's, in today's words.
    func keepingLets() -> Bingo.Scope {
        var out = self
        var base = self
        base.now = nil
        base.each = nil
        base.missing = nil
        base.kept = [:]
        var table: [String: Bingo.Value] = [:]
        for name in program.keepable(beats: Set(beats.keys), frame: frame != nil) {
            base.kept = table
            var context = Bingo.Context(scope: base, active: ["let " + name])
            if let v = try? context.value(program.lets[name]!.body) { table[name] = v }
        }
        out.kept = table
        return out
    }

    /// This scope with `kept` set to `table`, a table `keepingLets()` made for a scope of the same program, beats,
    /// frame, style and shots.
    func keeping(_ table: [String: Bingo.Value]) -> Bingo.Scope {
        var out = self
        out.kept = table
        return out
    }
}
