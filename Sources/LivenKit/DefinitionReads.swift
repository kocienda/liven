import Foundation

extension Bingo.Program {
    /// The names a body reads as values and the functions it calls, as `Expression.references` gives them: of a
    /// definition, itself and every `let` it names and `fn` it calls that the program defines, and so on through them.
    struct Reach: Equatable {
        var names = Set<String>()
        var calls = Set<String>()
        /// The lists read by name (`Program.listNames`), a `let` that stands for one among them.
        var lists = Set<String>()

        mutating func join(_ other: Reach) {
            names.formUnion(other.names)
            calls.formUnion(other.calls)
            lists.formUnion(other.lists)
        }
    }

    /// Each `let`'s and each `fn`'s reach, by name: what a formula reads through a definition is that definition's
    /// entry, so a kept formula joins the entries of the definitions it names and walks no body.
    struct Reaches: Equatable {
        var lets: [String: Reach] = [:]
        var functions: [String: Reach] = [:]

        /// The entries with each name of `gone` taken out of every one: a template's table for a program it gives
        /// with those bare holes filled by numbers, which hold no name.
        func removing(_ gone: Set<String>) -> Reaches {
            guard !gone.isEmpty else { return self }
            var out = self
            for k in out.lets.keys { out.lets[k]!.names.subtract(gone) }
            for k in out.functions.keys { out.functions[k]!.names.subtract(gone) }
            return out
        }
    }

    /// Makes the table: each definition's own names and calls taken once, then each reach the union of its own and
    /// the reaches of the definitions it names and calls. A name is followed to the program's `let` of that name and
    /// a call to its `fn` as the walk follows them, a `fn`'s parameter of a `let`'s name included, so a definition
    /// may reach itself; where one does, each entry is the union over the definitions it reaches, found one by one.
    mutating func keepReaches() {
        enum Node: Hashable { case `let`(String), fn(String) }
        var own: [Node: Reach] = [:]
        for l in lets.values {
            var r = Reach()
            l.body.references(names: &r.names, calls: &r.calls)
            listNames(in: l.body, into: &r.lists)
            own[.let(l.name)] = r
        }
        for f in functions.values {
            var r = Reach()
            f.body.references(names: &r.names, calls: &r.calls)
            listNames(in: f.body, into: &r.lists)
            own[.fn(f.name)] = r
        }
        func next(_ r: Reach) -> [Node] {
            r.names.filter { lets[$0] != nil }.map { Node.let($0) } + r.calls.filter { functions[$0] != nil }.map { Node.fn($0) }
        }
        /// The walk's state, held by reference so every call of `reach` shares it.
        final class Walk {
            var done: [Node: Reach] = [:]
            var onPath = Set<Node>()
            var cyclic = false
        }
        let walk = Walk()
        func reach(_ n: Node) -> Reach {
            if let r = walk.done[n] { return r }
            var r = own[n]!
            guard walk.onPath.insert(n).inserted else {
                walk.cyclic = true
                return r
            }
            for m in next(own[n]!) { r.join(reach(m)) }
            walk.onPath.remove(n)
            walk.done[n] = r
            return r
        }
        for n in own.keys { _ = reach(n) }
        var done = walk.done
        if walk.cyclic {
            // A definition on a loop was joined before the loop closed: work each out from what it reaches.
            done = [:]
            for n in own.keys {
                var r = Reach(), seen: Set<Node> = [n], queue = [n]
                while let m = queue.popLast() {
                    r.join(own[m]!)
                    for k in next(own[m]!) where seen.insert(k).inserted { queue.append(k) }
                }
                done[n] = r
            }
        }
        var out = Reaches()
        for (n, r) in done {
            switch n {
            case .let(let name): out.lets[name] = r
            case .fn(let name): out.functions[name] = r
            }
        }
        reaches = out
        keepInputs()
        inputsMemo = InputsMemo()
    }

    /// What `e` reads in all: its own names and calls joined with the reach of each definition among them, from the
    /// table where the program has one, else by walking the definitions it reaches as they stand.
    func reach(of e: Bingo.Expression) -> Reach {
        var r = Reach()
        e.references(names: &r.names, calls: &r.calls)
        listNames(in: e, into: &r.lists)
        if let reaches {
            let first = r
            for s in first.names { if let more = reaches.lets[s] { r.join(more) } }
            for f in first.calls { if let more = reaches.functions[f] { r.join(more) } }
            return r
        }
        var seen = Set<String>()
        var queue = [r]
        while let here = queue.popLast() {
            for s in here.names where lets[s] != nil && seen.insert("let " + s).inserted {
                var more = Reach()
                lets[s]!.body.references(names: &more.names, calls: &more.calls)
                listNames(in: lets[s]!.body, into: &more.lists)
                r.join(more)
                queue.append(more)
            }
            for f in here.calls where functions[f] != nil && seen.insert("fn " + f).inserted {
                var more = Reach()
                functions[f]!.body.references(names: &more.names, calls: &more.calls)
                listNames(in: functions[f]!.body, into: &more.lists)
                r.join(more)
                queue.append(more)
            }
        }
        return r
    }
}
