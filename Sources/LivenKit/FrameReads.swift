import CoreGraphics
import Foundation

/// What a `frame` formula's readers give, `at`, `size`, `tilt`, `land` and `leave`, and the check, made when the
/// scene is read, that no thing's pose is worked out from its own.
extension Scene {
    func actor(_ x: Target) -> Actor {
        switch x {
        case .shape(let n): return actors[n]
        case .group(let i): return groups[i]
        }
    }

    /// How a refusal names a thing: its `id` or group name, else where the file writes it, else its kind and place.
    func label(_ x: Target) -> String {
        if let name = named.filter({ $0.value == x }).keys.min() { return name }
        let a = actor(x)
        return a.address.map { "\($0)" } ?? a.name
    }

    /// The name a read reaches, as the scene knows it: the formula's group copy renames it, a copy appends `-<k+1>`,
    /// and a prop's use holds it (`<use>/<name>`). `base` is the same with no copy, for counting a thing's copies.
    func lookup(_ name: String, copy: Int?, for kept: Bingo.Kept) -> (base: String, thing: Target?) {
        let renamed = kept.renames[name] ?? name
        let local = copy.map { "\(renamed)-\($0 + 1)" } ?? renamed
        let key = kept.namespace.map { Props.scoped(local, in: $0) } ?? local
        let base = kept.namespace.map { Props.scoped(renamed, in: $0) } ?? renamed
        return (base, named[key])
    }

    /// How many copies `base` was made in by an `each`: `<base>-1` on.
    func copies(of base: String) -> Int {
        var n = 0
        while named["\(base)-\(n + 1)"] != nil { n += 1 }
        return n
    }

    /// The refusal of a name no thing has, listing the names the formula may read.
    func unknown(_ name: String, for kept: Bingo.Kept) -> String {
        var there = named.keys.sorted()
        if let ns = kept.namespace {
            there = there.filter { $0.hasPrefix(ns + "/") }.map { String($0.dropFirst(ns.count + 1)) }
        }
        let shown = there.prefix(30).joined(separator: ", ") + (there.count > 30 ? ", …" : "")
        return "`\(name)` is no thing's `id` or group's name (there are: \(shown.isEmpty ? "none" : shown))"
    }

    /// When a thing's arrival ends: a `fly`'s `land`, an `appear`'s `at + 1.2·dur`, else 0.
    func landing(_ a: Actor) -> Double {
        switch a.enter {
        case .fly(let e): return e.land
        case .appear(let e): return e.at + 1.2 * e.dur
        case .still: return 0
        }
    }

    /// What a reader in `kept`, a formula of `a`, gives at `t`. A place, size or tilt is the thing as it stands in
    /// the frame then, or at rest while it is not in it, taken into the space `a` is written in: through its group's
    /// pose by one scale and one turn where that is the group's whole placement, else through the group's inverse.
    func read(_ r: Bingo.Read, for kept: Bingo.Kept, reader a: Actor, at t: Double) throws -> Bingo.Value {
        let (base, found) = lookup(r.name, copy: r.copy, for: kept)
        guard let x = found else {
            if let k = r.copy {
                let n = copies(of: base)
                if n > 0 { throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` has \(n) copies, 0 to \(n - 1), not \(k)") }
            }
            throw Bingo.Failure(offset: r.offset, expected: unknown(r.name, for: kept))
        }
        let target = actor(x)
        switch r.what {
        case "land":
            return .number(landing(target))
        case "leave":
            let gone = Scene.gone(target, groups: groups)
            guard gone.isFinite else { throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` never leaves") }
            return .number(gone)
        case "size":
            if case .group = x { throw Bingo.Failure(offset: r.offset, expected: Scene.groupHasNoSize(r.name)) }
        default:
            break
        }
        let p = framePose(target, t)?.0 ?? restFrame(target)
        var px = p.x, py = p.y, tilt = p.tilt, w = p.w, h = p.h
        if let i = a.parent {
            let g = framePose(groups[i], t)?.0 ?? restFrame(groups[i])
            if Scene.similarity(g) {
                let s = g.w
                let dx = (px - g.x) / s, dy = (py - g.y) / s
                let c = Bingo.cosine(g.tilt), n = Bingo.sine(g.tilt)
                px = dx * c + dy * n
                py = -dx * n + dy * c
                tilt -= g.tilt
                w /= abs(s)
                h /= abs(s)
            } else {
                let inverse = g.frameMatrix(group: true).inverted()
                let q = CGPoint(x: px, y: py).applying(inverse)
                px = Double(q.x)
                py = Double(q.y)
                tilt = Scene.turned(tilt, through: inverse)
                w *= Double(hypot(inverse.a, inverse.b))
                h *= Double(hypot(inverse.c, inverse.d))
            }
        }
        switch r.what {
        case "at": return .point(px, py)
        case "size": return .point(w, h)
        default: return .number(tilt)
        }
    }

    static func groupHasNoSize(_ name: String) -> String {
        "`\(name)` is a group, which has no size: it is sized by `scale`"
    }

    /// The things a read whose copy reads a `sum`'s index reaches, for the loop check. The copy is first worked out
    /// with every index at 0, so a copy that reads `t`, `pose` or a reader is refused as any copy that does is. A copy
    /// that is the index itself reads copies 0 to `count - 1`, its count worked out when the file is read; any other
    /// copy of an index, or a count known only in a frame, reads every copy of the name. A name with no copies is
    /// refused as an unknown name is, and `size` of a group as it is for any copy; `land` and `leave` read no pose, so
    /// they reach nothing.
    func totalReads(_ what: String, _ name: String, copy: Bingo.Expression, over: Bingo.Over, for kept: Bingo.Kept) throws -> [Target] {
        do {
            _ = try Bingo.evaluate(copy, in: kept.scope, binding: Dictionary(uniqueKeysWithValues: over.indices.map { ($0, Bingo.Value.number(0)) }))
        } catch let f as Bingo.Failure {
            throw LivenError("`\(kept.path)` is `\(kept.text)`: the copy `\(what)` reads is worked out when the file is read: \(f)")
        }
        let (base, _) = lookup(name, copy: nil, for: kept)
        let all = copies(of: base)
        guard all > 0 else { throw LivenError("`\(kept.path)`: `\(what)('\(name)', …)`: \(unknown(name, for: kept))") }
        if what == "land" || what == "leave" { return [] }
        var reached = all
        if over.bare, case .number(let d)? = try? Bingo.evaluate(over.count, in: kept.scope), d >= 0, d == d.rounded() {
            reached = min(Int(d), all)
        }
        let targets = (0..<reached).compactMap { lookup(name, copy: $0, for: kept).thing }
        if what == "size", targets.contains(where: { if case .group = $0 { return true } else { return false } }) {
            throw LivenError("`\(kept.path)`: `size('\(name)', …)`: \(Scene.groupHasNoSize(name))")
        }
        return targets
    }

    /// The things whose poses `x`'s pose is worked out from, each with how. These are every way `posed` reads
    /// another pose: the group it is in (`framePose`), the shapes a path built by `op` is built from
    /// (`frameOutline`), the shapes its moves travel `along` (`travel`, whose groups are those shapes' own
    /// dependencies), and what its `frame` formulas read (`reads`). A new read of another pose inside `posed` must be
    /// added here, or a loop through it reaches a draw and never ends.
    func dependencies(_ x: Target, reads: [Target: [Target]]) -> [(thing: Target, how: String)] {
        let a = actor(x)
        var out: [(thing: Target, how: String)] = []
        if let p = a.parent { out.append((.group(p), "is in")) }
        for n in a.operands { out.append((.shape(n), "is built from")) }
        for m in a.moves {
            if case .shape(let n, _, _, _)? = m.along { out.append((.shape(n), "travels along")) }
        }
        for y in reads[x] ?? [] { out.append((y, "reads")) }
        return out
    }

    /// Refuses, when the scene is read, a `frame` read of a name no thing has, `size` of a group, a copy worked out
    /// from what is known only in a frame, and a loop of things that passes through a read: each thing's pose would
    /// be worked out from its own. A copy that is no whole number from 0, or past the copies, adds nothing here; a
    /// frame that makes the read refuses it.
    func checkReads() throws {
        var reads: [Target: [Target]] = [:]
        let things = groups.indices.map { Target.group($0) } + actors.indices.map { Target.shape($0) }
        for x in things {
            let a = actor(x)
            for key in Scene.frameKeys {
                guard let kept = a.frame[key] else { continue }
                for r in kept.reads() {
                    if let over = r.over {
                        // A copy that reads a `sum`'s index reads each copy the index runs over.
                        for target in try totalReads(r.what, r.name, copy: r.copy!, over: over, for: kept) {
                            reads[x, default: []].append(target)
                        }
                        continue
                    }
                    var k: Int?
                    if let e = r.copy {
                        let v: Bingo.Value
                        do {
                            v = try Bingo.evaluate(e, in: kept.scope)
                        } catch let f as Bingo.Failure {
                            throw LivenError("`\(kept.path)` is `\(kept.text)`: the copy `\(r.what)` reads is worked out when the file is read: \(f)")
                        }
                        guard case .number(let d) = v, d >= 0, d == d.rounded(), d < 1e9 else { continue }
                        k = Int(d)
                    }
                    let (base, found) = lookup(r.name, copy: k, for: kept)
                    guard let target = found else {
                        if k != nil, copies(of: base) > 0 { continue }
                        throw LivenError("`\(kept.path)`: `\(r.what)('\(r.name)')`: \(unknown(r.name, for: kept))")
                    }
                    if r.what == "size", case .group = target {
                        throw LivenError("`\(kept.path)`: `size('\(r.name)')`: \(Scene.groupHasNoSize(r.name))")
                    }
                    // When a thing lands or leaves comes from its acts alone, so reading it reads no pose.
                    if r.what == "land" || r.what == "leave" { continue }
                    reads[x, default: []].append(target)
                }
            }
        }
        // A loop through a read edge `x → y` is a way back from `y` to `x`.
        for x in things {
            for y in reads[x] ?? [] {
                var came: [Target: (from: Target, how: String)] = [:]
                var queue = [y], seen: Set<Target> = [y]
                var reached = y == x
                while !reached, !queue.isEmpty {
                    let u = queue.removeFirst()
                    for (v, how) in dependencies(u, reads: reads) where !seen.contains(v) {
                        seen.insert(v)
                        came[v] = (u, how)
                        if v == x { reached = true; break }
                        queue.append(v)
                    }
                }
                guard reached else { continue }
                var steps: [(how: String, to: Target)] = []
                var at = x
                while at != y, let back = came[at] {
                    steps.insert((back.how, at), at: 0)
                    at = back.from
                }
                var text = "`\(label(x))` reads `\(label(y))`"
                for s in steps { text += ", which \(s.how) `\(label(s.to))`" }
                throw LivenError("\(text): a thing cannot read itself, through others or not")
            }
        }
    }
}
