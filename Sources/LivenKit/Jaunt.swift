import Foundation

/// How far past true a thing moves: its `jaunt`, the one number the laws of motion (`docs/motion.md`) multiply by.
/// Read from the nearest of a thing's own `jaunt` (a shape, a group or a use, the nearest above it winning as
/// `material` does), the movie's top-level `jaunt`, its style's `[motion] jaunt`, and 0. Fixed for the movie.
public enum Jaunt {
    /// The most a `jaunt` may be; 1 is a manner's full measure.
    public static let most = 2.0

    /// The trip a `dur` is written for: a trip of this many px takes `dur` under the law of timing.
    public static let tripDistance = 600.0

    /// The law of timing, `trip_time(dur, distance)`: `dur` times the square root of `distance` over `tripDistance`,
    /// times the fourth root of `weight`, held between a half and twice `dur`, then laid between `dur` and that by
    /// `jaunt` held to 1. So a true thing (`jaunt` 0) takes `dur` whatever its trip, and a thing of no material (weight
    /// 1) going 600 px takes `dur` at any jaunt.
    public static func tripTime(dur: Double, distance: Double, weight: Double, jaunt: Double) -> Double {
        let timed = dur * (distance / tripDistance).squareRoot() * pow(weight, 0.25)
        let held = min(max(timed, dur / 2), dur * 2)
        return dur + (held - dur) * min(max(jaunt, 0), 1)
    }

    /// The `jaunt` a table writes, checked: a number from 0 to `most`; nil where it writes none.
    static func read(_ t: Table, _ key: String = "jaunt") throws -> Double? {
        guard t.has(key) else { return nil }
        guard let j = Table.double(t.values[key]), j.isFinite, (0...most).contains(j) else {
            throw LivenError("\(t.here(key)) is how far past true a thing moves, a number from 0 (true) to 2 (the most); 1 is a manner's full measure" + t.note(key))
        }
        return j
    }

    /// A jaunt as `liven check` writes it: a whole number bare, else to two places with no trailing zero.
    static func written(_ j: Double) -> String {
        if j == j.rounded() { return String(Int(j)) }
        var s = String(format: "%.2f", j)
        while s.hasSuffix("0") { s.removeLast() }
        return s
    }
}

extension Scene {
    /// Each thing's `jauntOf`: its own `jaunt`, else the nearest group's above it, else `movie`, the movie's own or its
    /// style's. A cast member's use is a group, so a use's `jaunt` reaches every part and shape of it.
    static func resolveJaunts(groups: inout [Actor], actors: inout [Actor], movie: Double) {
        // Each group's answer kept by its index, a walk bounded as `resolveMaterials`' is.
        var known = [Double?](repeating: nil, count: groups.count)
        func ofGroup(_ g: Int) -> Double {
            if let k = known[g] { return k }
            var up: Int? = g, steps = 0
            var found = movie
            while let u = up, steps < groups.count {
                if let own = groups[u].jaunt { found = own; break }
                up = groups[u].parent
                steps += 1
            }
            known[g] = found
            return found
        }
        for g in groups.indices { groups[g].jauntOf = ofGroup(g) }
        for i in actors.indices { actors[i].jauntOf = actors[i].jaunt ?? actors[i].parent.map(ofGroup) ?? movie }
    }

    /// The jaunt the movie gives a thing that sets none: its own top-level `jaunt`, else its style's.
    var movieJauntTaken: Double { jaunt ?? env.style.motion.jaunt }

    /// The `jaunt:` line of `liven check`, where any thing's jaunt is above 0: the movie's, where it comes from, and
    /// how many things set their own. Nil where every thing's is 0, as every movie written before the dial is.
    var jauntLine: String? {
        let all = groups + actors
        guard all.contains(where: { $0.jauntOf > 0 }) else { return nil }
        let from = jaunt != nil ? "the movie's" : env.style.motion.jaunt > 0 ? "the style's" : "none set"
        let own = all.filter { $0.jaunt != nil }.count
        let things = own == 0 ? "" : own == 1 ? ", 1 thing sets its own" : ", \(own) things set their own"
        return "jaunt: \(Jaunt.written(movieJauntTaken)) (\(from))\(things)"
    }

    /// The movie's jaunt as the Document pane shows it: its own top-level `jaunt`, nil where it writes none, and its
    /// style's `[motion] jaunt`, which it takes then.
    public var movieJaunt: (own: Double?, style: Double) { (jaunt, env.style.motion.jaunt) }

    /// A thing's jaunt as the Arrange pane shows it: the `jaunt` it writes, nil where it writes none, and the jaunt it
    /// takes, its own or the nearest group's above it or the movie's. Nil for an address that is no shape or group.
    public func jauntReading(at address: SceneFile.Address) -> (own: Double?, taken: Double)? {
        guard let a = groups.first(where: { $0.address == address }) ?? actors.first(where: { $0.address == address }) else { return nil }
        return (a.jaunt, a.jauntOf)
    }

    /// The jaunt of `x`, fixed for the movie.
    func jaunt(of x: Target) -> Double { actorAt(x).pointee.jauntOf }

    /// What `jaunt('name')` gives, read in `kept`: the named thing's jaunt, or, with no name, that of `own`, the thing
    /// the formula is on. A name no thing has is refused as every reader refuses it.
    func readJaunt(_ r: Bingo.Read, in kp: UnsafePointer<Bingo.Kept>, own: Target?) throws -> Bingo.Value {
        if r.name.isEmpty {
            guard let own else {
                throw Bingo.Failure(offset: r.offset, expected: "`jaunt()` reads the thing its formula is on, and this formula is on none: name the thing, as `jaunt('ball')`")
            }
            return .number(jaunt(of: own))
        }
        let (base, found) = lookup(r.name, copy: r.copy, in: kp)
        guard let x = found else {
            if let k = r.copy, copies(of: base) > 0 {
                throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` has \(copies(of: base)) copies, 0 to \(copies(of: base) - 1), not \(k)")
            }
            throw Bingo.Failure(offset: r.offset, expected: unknown(r.name, in: kp))
        }
        return .number(jaunt(of: x))
    }

    /// The reads that are fixed for the movie and answered off the things themselves, `material`, `jaunt` and `hang`,
    /// which every reader of a formula hands to `readFixed` rather than to the readers of a pose. Three comparisons,
    /// since every read of every formula asks it.
    static func isFixed(_ what: String) -> Bool { what == "material" || what == "jaunt" || what == "hang" }

    /// A fixed read answered: `material`, `jaunt` or `hang`.
    func readFixed(_ r: Bingo.Read, for kept: borrowing Bingo.Kept, own: Target?) throws -> Bingo.Value {
        try withUnsafePointer(to: kept) { try readFixed(r, in: $0, own: own) }
    }

    /// `readFixed` in the link at `kp`, read where it stands.
    func readFixed(_ r: Bingo.Read, in kp: UnsafePointer<Bingo.Kept>, own: Target?) throws -> Bingo.Value {
        switch r.what {
        case "jaunt": return try readJaunt(r, in: kp, own: own)
        case "hang": return try readHang(r, in: kp, own: own)
        default: return try readMaterial(r, in: kp, own: own)
        }
    }
}
