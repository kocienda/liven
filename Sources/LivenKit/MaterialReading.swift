import Foundation

/// What a thing is made of, as the scene reads it: the `material` a shape, a group, a part, a cast member or a use
/// names, the nearest winning, and the one resolver every reader of a bounce, a friction, a mass or a give asks.
extension Scene {
    /// The material a table names, checked against the style's and those lent to every style; nil where it names none.
    static func readMaterial(_ t: Table, _ style: Style) throws -> String? {
        guard let name = try t.string("material") else { return nil }
        guard style.material(name) != nil else {
            throw LivenError("\(t.here("material")) names `\(name)`: \(style.unknownMaterial(name))")
        }
        return name
    }

    /// Each thing's `madeOf`: its own `material`, else the nearest group's above it. A cast member's use carries the
    /// member's top-level `material` unless it writes its own, and each part its own, so in the expanded scene a
    /// shape's own wins, then its part's and the parts above it, then the use's or the member's.
    static func resolveMaterials(groups: inout [Actor], actors: inout [Actor]) {
        // Each group's answer kept by its index; a walk ends at a group's own, the top, or past as many steps as there
        // are groups, which only a loop of parents takes, so no set of the groups seen is made.
        var known = [String??](repeating: nil, count: groups.count)
        func ofGroup(_ g: Int) -> String? {
            if let k = known[g] { return k }
            var up: Int? = g, steps = 0
            var found: String?
            while let u = up, steps < groups.count {
                if let own = groups[u].material { found = own; break }
                up = groups[u].parent
                steps += 1
            }
            known[g] = .some(found)
            return found
        }
        for g in groups.indices { groups[g].madeOf = ofGroup(g) }
        for i in actors.indices { actors[i].madeOf = actors[i].material ?? actors[i].parent.flatMap(ofGroup) }
    }

    /// The `mm` a group's table writes, px per millimeter of its own space, checked: a number more than 0; nil where it
    /// writes none.
    static func readMillimeters(_ t: Table) throws -> Double? {
        guard t.has("mm") else { return nil }
        guard let mm = Table.double(t.values["mm"]), mm.isFinite, mm > 0 else {
            throw LivenError("\(t.here("mm")) is how many px a millimeter is in its own space, a number more than 0")
        }
        return mm
    }

    /// Each thing's `mmOf`: the nearest group's `mm` at or above it, nil under none. A cast member's use carries the
    /// member's top-level `mm` unless it writes its own, so every part and shape of it is laid by it.
    static func resolveMillimeters(groups: inout [Actor], actors: inout [Actor]) {
        var known: [Int: Double?] = [:]
        func ofGroup(_ g: Int) -> Double? {
            if let k = known[g] { return k }
            var seen: Set<Int> = []
            var up: Int? = g
            var found: Double?
            while let u = up, seen.insert(u).inserted {
                if let own = groups[u].mm { found = own; break }
                up = groups[u].parent
            }
            known[g] = found
            return found
        }
        for g in groups.indices { groups[g].mmOf = ofGroup(g) }
        for i in actors.indices { actors[i].mmOf = actors[i].parent.flatMap(ofGroup) }
    }

    /// Each thing's material laid into its `physics`, once, before the simulation is made: a `mass` it does not write
    /// is its material's `weight`, and where it collides a `bounce` or `friction` it does not write is its material's,
    /// and its `collide` is marked made of one, which is what lets a pair of two such things meet by `pairBounce`. A
    /// thing with no material is left as it is, so every movie written before materials bakes as it did.
    static func foldMaterials(groups: inout [Actor], actors: inout [Actor], style: Style) {
        func fold(_ a: inout Actor) {
            guard var p = a.physics, let name = a.madeOf, let m = style.material(name) else { return }
            if p.written["mass"] == nil { p.mass = m.weight; p.weighed = true }
            if var c = p.collide {
                if p.written["bounce"] == nil { c.bounce = m.bounce }
                if p.written["friction"] == nil { c.friction = m.friction }
                c.material = true
                p.collide = c
            }
            a.physics = p
        }
        for i in groups.indices { fold(&groups[i]) }
        for n in actors.indices { fold(&actors[n]) }
    }

    /// The bounce two colliding things meet with: where both are made of a material, the product of their bounces, so
    /// the deader side rules (rubber on metal 0.77, on cloth 0.13, clay on anything 0); where either is not, the larger,
    /// as a pair has always met. Against the frame's edge a thing takes its own bounce alone.
    static func pairBounce(_ a: Physics.Collide, _ b: Physics.Collide) -> Double {
        a.material && b.material ? a.bounce * b.bounce : max(a.bounce, b.bounce)
    }

    /// A body's weight in a contact, the inverse of its mass: a mass its material gives weighed by the body's area
    /// where `Material.weighsByArea` says so, in `Material.areaUnit`s, and any other mass as it is.
    static func contactWeight(_ p: Physics, area: Double) -> Double {
        guard p.weighed, Material.weighsByArea, area > 0 else { return 1 / p.mass }
        return 1 / (p.mass * area / Material.areaUnit)
    }

    /// The numbers of the material `x` is made of, frozen when the scene was read (`ActorCells`); nil for a thing
    /// with none anywhere above it.
    func materialNumbers(of x: Target) -> MaterialNumbers? {
        switch x {
        case .shape(let n):
            precondition(n >= 0 && n < cellCounts.actors, "no shape \(n)")
            return materialBase[n]
        case .group(let i):
            precondition(i >= 0 && i < cellCounts.groups, "no group \(i)")
            return materialBase[cellCounts.actors + i]
        }
    }

    /// The number `key` of `x`'s material that every reader uses: its own written `bounce`, `friction` or `mass`
    /// (for `weight`) where its `physics` writes one, else its material's, else the value a material leaves out,
    /// which is what a thing with no material has always been.
    func materialNumber(_ key: String, of x: Target) -> Double {
        // The thing's `physics` read through its pointer, so the actor is not copied whole to read one number.
        if let written = Scene.writtenNumber(key, physics: actorAt(x).pointee.physics) { return written }
        return materialNumbers(of: x)?[key] ?? Material.neutral[key] ?? 0
    }

    /// The number a thing writes itself in the place of its material's `key`; nil where it writes none.
    static func writtenNumber(_ key: String, physics: Physics?) -> Double? {
        switch key {
        case "bounce", "friction": physics?.written[key]
        case "weight": physics?.written["mass"]
        default: nil
        }
    }

    /// What `material('name', 'key')` gives, read in `kept`: the named thing's number, or, with no name, that of `own`,
    /// the thing the formula is on. A name no thing has is refused as every reader refuses it.
    func readMaterial(_ r: Bingo.Read, in kp: UnsafePointer<Bingo.Kept>, own: Target?) throws -> Bingo.Value {
        let key = r.key ?? "bounce"
        if r.name.isEmpty {
            guard let own else {
                throw Bingo.Failure(offset: r.offset, expected: "`material('\(key)')` reads the thing its formula is on, and this formula is on none: name the thing, as `material('ball', '\(key)')`")
            }
            return .number(materialNumber(key, of: own))
        }
        let (base, found) = lookup(r.name, copy: r.copy, in: kp)
        guard let x = found else {
            if let k = r.copy, copies(of: base) > 0 {
                throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` has \(copies(of: base)) copies, 0 to \(copies(of: base) - 1), not \(k)")
            }
            throw Bingo.Failure(offset: r.offset, expected: unknown(r.name, in: kp))
        }
        return .number(materialNumber(key, of: x))
    }
}
