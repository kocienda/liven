import Foundation

/// The text `liven bingo --eval` and `liven trace` print: one formula worked out, and a thing's values down a scene's
/// time. Both read what the engine already holds; neither draws.
public enum ValueText {
    /// `formula` worked out, as its value is written: a number, a point, or a word in quotes. With a scene its block's `let`s and
    /// `fn`s, its beats and the frame are in scope and the readers reach its things; with `thing` the formula reads
    /// as one of that thing's own, its names where the thing's are and `pose` the thing's acts' value of `key`
    /// (a `frame` key the thing takes); `at` is the scene's time, 0 where it is not given. A formula that breaks
    /// is refused as `liven check` refuses one, with where it breaks and what was expected there.
    public static func eval(_ formula: String, scene drawing: Drawing? = nil, at: Double? = nil, thing: String? = nil, key: String = "at") throws -> String {
        let text = formula.trimmingCharacters(in: .whitespaces).hasPrefix("=") ? formula : "= " + formula
        func refused(_ failure: Bingo.Failure) -> LivenError { LivenError("`--eval` is `\(text)`: \(failure)") }
        guard Scene.frameKeys.contains(key) else {
            throw LivenError("`--key` for `--eval` is one of \(Scene.frameKeys.map { "`\($0)`" }.joined(separator: ", ")), not `\(key)`")
        }
        do {
            guard let drawing else {
                if thing != nil { throw LivenError("`--thing` names a thing of a movie: give `--scene` too") }
                guard let at else { return try Bingo.evaluate(text, in: Bingo.Scope()).description }
                let kept = try Bingo.Kept(text: text, scope: Bingo.Scope(), path: "--eval")
                return try kept.evaluate(t: at, pose: nil, read: { r in
                    throw Bingo.Failure(offset: r.offset, expected: "a movie to read `\(r.name)` in: give `--scene`")
                }, strict: true, moment: { _ in
                    (pose: nil, read: { r in throw Bingo.Failure(offset: r.offset, expected: "a movie to read `\(r.name)` in: give `--scene`") }, names: [:], place: nil)
                }).description
            }
            guard let scene = drawing as? Scene else { throw LivenError("a choreography has no things a formula reads: `--scene` names a movie") }
            let t = at ?? 0
            var a: Scene.Actor? = nil
            if let thing {
                guard let x = scene.target(.named(thing)) ?? scene.target(address: thing) else { throw LivenError(scene.noThing(thing)) }
                a = scene.actor(x)
            }
            // A thing's own formula reads its names as the thing's do: in a cast member's use, or a group's copy. Its own is
            // the last link of a chain that no behavior wrote, whose scope is the behavior file's and not the thing's.
            // A behavior's link is at `….behave (name)` or `….behave[k] (name)`; a thing named `behaves` is not one.
            let own = a.flatMap { a in
                Scene.frameKeys.lazy.compactMap { a.frame[$0]?.last }.first { !Scene.isBehaviorLink($0) } ?? a.physics?.step.values.first
            }
            let kept = try Bingo.Kept(text: text, scope: own?.scope ?? scene.scope, path: "--eval", renames: own?.renames ?? [:], namespace: own?.namespace)
            var pose: Bingo.Value? = nil
            var place: Bingo.Value? = nil
            if let a {
                guard key != "size" || a.shape != nil else { throw LivenError("`\(thing!)` is a group, which has no `size`: it is sized by `scale`") }
                let takes = Scene.frameKeys(group: a.shape == nil, kind: a.shape == nil ? nil : a.kind, depth: a.depthPart || a.inDepthUse).filter { $0 != "glow" || a.glow != nil }
                guard takes.contains(key) else {
                    throw LivenError("`\(thing!)` is \(a.shape == nil ? "a group" : "a `\(a.kind)`"), which has no `\(key)` a formula sets: its `frame` takes \(takes.joined(separator: ", "))")
                }
                if let p = (try? scene.posed(a, t, strict: false, frames: false)) ?? nil { pose = scene.given(a, key: key, in: p.0, at: t) }
                // `place` as `applyFrame` gives it: an `at` formula's own `pose`, else where the thing's `at` chain puts it.
                if key == "at" {
                    place = pose
                } else if let p = (try? scene.posed(a, t, strict: false, frames: true)) ?? nil {
                    place = SweptPose(p.0).value("at")
                }
            }
            // A formula in a use that moves its params reads them as that use gives them.
            let resolver = a.flatMap { scene.paramResolver(for: $0, at: t, strict: true) }
            return try kept.evaluate(t: t, pose: pose, place: place, read: { try scene.read($0, for: kept, parent: a?.parent, at: t, own: a?.target) }, strict: true,
                                     param: resolver, use: a?.paramUse ?? -1, moment: { u in
                (pose: a.map { scene.actsValue($0, key: key, at: u) },
                 read: { try scene.read($0, for: kept, parent: a?.parent, at: u, moment: true, own: a?.target) },
                 names: [:],
                 place: a.map { scene.chainValue($0, key: "at", through: key == "at" ? -1 : Int.max, at: u) })
            }, momentParam: { u in a.flatMap { scene.paramResolver(for: $0, at: u, strict: true) } }).description
        } catch let failure as Bingo.Failure {
            throw refused(failure)
        }
    }

    /// `thing`'s values down the scene's time, one line every `every` seconds from 0 to its end: the time, then each
    /// key and its value, `—` where it has none (out of the frame, or past what the bake has reached). With no
    /// `key`, every key the thing has to show: its formulas' keys, then a simulated thing's place, velocity and
    /// states; a thing with none shows `at`. Then a line for each thing it touched, and when.
    public static func trace(_ drawing: Drawing, thing: String, key: String? = nil, every: Double = 0.25) throws -> [String] {
        guard let scene = drawing as? Scene else { throw LivenError("a choreography has no things to trace: name a movie") }
        guard every.isFinite, every > 0 else { throw LivenError("`--every` is a number of seconds above 0, not \(every)") }
        let rows = Int((scene.until / every + 1e-9).rounded(.down)) + 1
        guard rows <= 10_000 else { throw LivenError("`--every \(CastMembers.written(every))` gives \(rows) lines over the movie's \(CastMembers.written(scene.until)) s: give at most 10,000") }
        guard let x = scene.target(.named(thing)) ?? scene.target(address: thing) else { throw LivenError(scene.noThing(thing)) }
        let label = scene.label(x)
        let shown = scene.runKeys(x)
        let all = shown.isEmpty ? ["at"] : shown.keys
        let keys = key.map { [$0] } ?? all
        var runs: [ValueRun] = []
        for k in keys {
            guard let run = scene.run(x, key: k) else {
                let a = scene.actor(x)
                let takes = Scene.frameKeys(group: a.shape == nil, kind: a.shape == nil ? nil : a.kind, depth: a.depthPart || a.inDepthUse).filter { $0 != "glow" || a.glow != nil }
                let has = Array(Set(takes + shown.keys)).sorted { a, b in
                    let order = Scene.frameKeys + Scene.simulatedKeys + shown.states
                    return (order.firstIndex(of: a) ?? .max, a) < (order.firstIndex(of: b) ?? .max, b)
                }
                throw LivenError("`\(label)` has no `\(k)` to trace (it has: \(has.joined(separator: ", ")))")
            }
            runs.append(run)
        }
        let simulated = shown.simulated ? ", simulated" : ""
        var lines = ["\(label)\(simulated): \(keys.joined(separator: ", ")) every \(CastMembers.written(every)) s to \(CastMembers.written(scene.until)) s"]
        for r in 0..<rows {
            let t = Double(r) * every
            let cells = runs.map { "\($0.key) \($0.value(at: t).map(short) ?? "—")" }
            lines.append(([String(format: "%.2f", t)] + cells).joined(separator: "  "))
        }
        for hit in shown.hits { lines.append("hit \(hit.with) at \(String(format: "%.2f", hit.at)) s") }
        return lines
    }

    /// A value to two decimal places, with no trailing zeros: what a reader of a column of them needs. A word is
    /// written in quotes, as `--eval` writes it.
    public static func short(_ v: Bingo.Value) -> String {
        func n(_ d: Double) -> String {
            let r = (d * 100).rounded() / 100
            return CastMembers.written(r == 0 ? 0 : r)
        }
        switch v {
        case .number(let d): return n(d)
        case .point(let x, let y): return "[\(n(x)), \(n(y))]"
        case .point3(let x, let y, let z): return "[\(n(x)), \(n(y)), \(n(z))]"
        case .word: return v.description
        case .list(let parts): return "[" + parts.map(short).joined(separator: ", ") + "]"
        case .turn, .transform: return Bingo.written(v, places: n)
        }
    }
}

extension Scene {
    /// The thing the scene file writes at `address` (`shape[3]`, `group.ring`), its first copy; nil for one it does
    /// not write, or text that is no address.
    func target(address text: String) -> Target? {
        guard let address = try? SceneFile.Address(parsing: text) else { return nil }
        return target(.address(address, copy: nil))
    }

    /// The refusal of a name no thing has, listing the names there are.
    func noThing(_ name: String) -> String {
        let there = named.keys.sorted()
        let shown = there.count > 40 ? there.prefix(40).joined(separator: ", ") + ", …" : there.joined(separator: ", ")
        return "no thing `\(name)` in the movie: name a shape's `id` or a group's name, or where the file writes it (`shape[3]`)" + (there.isEmpty ? "" : " (there are: \(shown))")
    }
}
