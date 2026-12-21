import CoreGraphics
import Foundation

/// A scene's actors and groups in storage of their own, made once when the scene is read and never changed, freed
/// with it: what `Scene.actorAt` and `groupAt` hand out pointers into. Beside them, each thing's material as the
/// plain numbers a reader takes of it (`MaterialNumbers`), resolved through the style once here, the actors' and
/// then the groups', so a reader in the sweep copies no `Style` and resolves no `like` chain.
final class ActorCells {
    let actors: UnsafeMutablePointer<Scene.Actor>
    let groups: UnsafeMutablePointer<Scene.Actor>
    let materials: UnsafeMutablePointer<MaterialNumbers?>
    let actorCount: Int
    let groupCount: Int

    init(actors all: [Scene.Actor], groups gs: [Scene.Actor], material: (String) -> Material?) {
        actorCount = all.count
        groupCount = gs.count
        actors = .allocate(capacity: max(all.count, 1))
        groups = .allocate(capacity: max(gs.count, 1))
        _ = UnsafeMutableBufferPointer(start: actors, count: all.count).initialize(from: all)
        _ = UnsafeMutableBufferPointer(start: groups, count: gs.count).initialize(from: gs)
        materials = .allocate(capacity: max(all.count + gs.count, 1))
        var resolved: [String: MaterialNumbers?] = [:]
        // Each thing's material read through its index, the actors' and then the groups', so no actor is copied.
        for k in 0 ..< all.count + gs.count {
            let madeOf = k < all.count ? all[k].madeOf : gs[k - all.count].madeOf
            let numbers = madeOf.flatMap { name in
                if let known = resolved[name] { return known }
                let found = material(name).map(MaterialNumbers.init)
                resolved[name] = found
                return found
            }
            (materials + k).initialize(to: numbers)
        }
    }

    deinit {
        actors.deinitialize(count: actorCount)
        groups.deinitialize(count: groupCount)
        materials.deinitialize(count: actorCount + groupCount)
        actors.deallocate()
        groups.deallocate()
        materials.deallocate()
    }
}

/// What a `frame` formula's readers give, `at`, `size`, `tilt`, `land` and `leave`, and `along`, `heading` and
/// `length` of an outline, and the check, made when the scene is read, that no thing's pose is worked out from its own.
extension Scene {
    func actor(_ x: Target) -> Actor {
        switch x {
        case .shape(let n): return actors[n]
        case .group(let i): return groups[i]
        }
    }

    /// Whether thing `x` has a `frame` formula, read in place, so a pass over every thing copies only those that do.
    func framed(_ x: Target) -> Bool {
        switch x {
        case .shape(let n): return !actors[n].frame.isEmpty
        case .group(let i): return !groups[i].frame.isEmpty
        }
    }

    /// The actor `x` names, where it stands in the scene's own storage (`ActorCells`), read through the pointer and
    /// never copied out: valid while the scene lives, and held by no caller past its own return, the invariant
    /// `runChain` reads its actor by. An actor read out of `actors` or `groups` is copied whole, every table it holds
    /// retained and released again on whichever worker reads it, and the readers of a frame read one on every
    /// worker at once. Read a field through it, or hand the pointer on; `pointee` handed to a function that takes
    /// an `Actor` is a copy again.
    func actorAt(_ x: Target) -> UnsafePointer<Actor> {
        switch x {
        case .shape(let n):
            precondition(n >= 0 && n < cellCounts.actors, "no shape \(n)")
            return actorBase + n
        case .group(let i):
            precondition(i >= 0 && i < cellCounts.groups, "no group \(i)")
            return groupBase + i
        }
    }

    /// Group `i`'s actor, read where it stands as `actorAt` reads one.
    func groupAt(_ i: Int) -> UnsafePointer<Actor> {
        precondition(i >= 0 && i < cellCounts.groups, "no group \(i)")
        return groupBase + i
    }

    /// How a refusal names a thing: its `id` or group name, else where the file writes it, else its kind and place.
    func label(_ x: Target) -> String {
        if let name = named.filter({ $0.value == x }).keys.min() { return name }
        let a = actor(x)
        return a.address.map { "\($0)" } ?? a.name
    }

    /// The name a read reaches, as the scene knows it: the formula's group copy renames it, a copy appends `-<k+1>`,
    /// and a cast member's use holds it (`<use>/<name>`). `base` is the same with no copy, for counting a thing's copies.
    func lookup(_ name: String, copy: Int?, for kept: borrowing Bingo.Kept) -> (base: String, thing: Target?) {
        withUnsafePointer(to: kept) { lookup(name, copy: copy, in: $0) }
    }

    /// `lookup` in the link at `kp`, read where it stands. The sweep's readers hold a link by its pointer and hand
    /// the pointer down, since handing `kp.pointee` on, even to a `borrowing` parameter, copies the whole `Kept`,
    /// every table it holds retained and released again, at every read.
    func lookup(_ name: String, copy: Int?, in kp: UnsafePointer<Bingo.Kept>) -> (base: String, thing: Target?) {
        // A movie's shot scoped its names before the copies were made, so a copy's renames are keyed by the
        // scoped name; and a name of another shot, `<shot>/<name>`, is read as written.
        if let shots = env.shots, let ns = kp.pointee.namespace, shots.shotIndex(ofGroup: ns) != nil {
            let scoped = CastMembers.scoped(name, in: ns)
            let renamed = kp.pointee.renames[scoped] ?? kp.pointee.renames[name].map { CastMembers.scoped($0, in: ns) } ?? scoped
            let key = copy.map { "\(renamed)-\($0 + 1)" } ?? renamed
            if named[key] == nil, name.contains("/") {
                let asWritten = kp.pointee.renames[name] ?? name
                return (asWritten, named[copy.map { "\(asWritten)-\($0 + 1)" } ?? asWritten])
            }
            return (renamed, named[key])
        }
        let renamed = kp.pointee.renames[name] ?? name
        let local = copy.map { "\(renamed)-\($0 + 1)" } ?? renamed
        let key = kp.pointee.namespace.map { CastMembers.scoped(local, in: $0) } ?? local
        let base = kp.pointee.namespace.map { CastMembers.scoped(renamed, in: $0) } ?? renamed
        return (base, named[key])
    }

    /// How many copies `base` was made in by an `each`: `<base>-1` on.
    func copies(of base: String) -> Int {
        var n = 0
        while named["\(base)-\(n + 1)"] != nil { n += 1 }
        return n
    }

    /// The refusal of a name no thing has, listing the names the formula may read.
    func unknown(_ name: String, for kept: borrowing Bingo.Kept) -> String {
        withUnsafePointer(to: kept) { unknown(name, in: $0) }
    }

    /// `unknown` in the link at `kp`, read where it stands.
    func unknown(_ name: String, in kp: UnsafePointer<Bingo.Kept>) -> String {
        var there = named.keys.sorted()
        if let ns = kp.pointee.namespace {
            there = there.filter { $0.hasPrefix(ns + "/") }.map { String($0.dropFirst(ns.count + 1)) }
        }
        let shown = there.prefix(30).joined(separator: ", ") + (there.count > 30 ? ", …" : "")
        let full = kp.pointee.namespace.map { "\($0)/\(name)" } ?? name
        let why = (leftOut[full] ?? leftOut[name]).map { " (`\(name)` is left out by its `hide` formula, `\($0)`)" } ?? ""
        return "`\(name)` is no thing's `id` or group's name (there are: \(shown.isEmpty ? "none" : shown))" + why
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
    func read(_ r: Bingo.Read, for kept: borrowing Bingo.Kept, reader a: Actor, at t: Double) throws -> Bingo.Value {
        try withUnsafePointer(to: kept) { kp in try withUnsafePointer(to: a) { try read(r, in: kp, reader: $0, at: t) } }
    }

    /// `read` for the reader at `ap` in the link at `kp`, both read where they stand, as `runChain`'s readers hand
    /// them (`lookup(_:copy:in:)` says why a link is handed down by its pointer).
    func read(_ r: Bingo.Read, in kp: UnsafePointer<Bingo.Kept>, reader ap: UnsafePointer<Actor>, at t: Double) throws -> Bingo.Value {
        if Scene.isFixed(r.what) { return try readFixed(r, in: kp, own: ap.pointee.target) }
        // A speed or strike reader given no name reads the thing its formula is on.
        if r.name.isEmpty, r.second == nil, Bingo.ownReaders.contains(r.what) {
            guard let x = ap.pointee.target else { throw Bingo.Failure(offset: r.offset, expected: Bingo.readsOwnThing(r.what)) }
            if Bingo.speedReaders.contains(r.what), ap.pointee.simulation == nil {
                return speedRead(r.what, x, parent: ap.pointee.parent, at: t, acts: true, since: ap.pointee.underClock ? nil : kp.pointee.window?.lowerBound)
            }
            return try read(r, in: kp, parent: ap.pointee.parent, at: t, own: x)
        }
        // A thing's own speed is its acts': its formulas are being worked out, so none of them is read.
        if Bingo.speedReaders.contains(r.what), r.second == nil, ap.pointee.simulation == nil, let x = ap.pointee.target, lookup(r.name, copy: r.copy, in: kp).1 == x {
            return speedRead(r.what, x, parent: ap.pointee.parent, at: t, acts: true, since: ap.pointee.underClock ? nil : kp.pointee.window?.lowerBound)
        }
        return try read(r, in: kp, parent: ap.pointee.parent, at: t)
    }

    /// What a reader in `kept` gives at `t`, taken into the space of the group `parent`, or the frame's with none.
    /// In a `moment` (`ago` or `at_time`), a simulated thing's place is the bake's at `t`, else its acts' or its place
    /// at rest, with none of its `frame` formulas worked out: what the bake keeps may be read at any moment. A speed or
    /// strike reader given no name reads `own`, the thing the formula is on, and is refused where there is none.
    func read(_ r: Bingo.Read, for kept: borrowing Bingo.Kept, parent: Int?, at t: Double, moment: Bool = false, own: Target? = nil) throws -> Bingo.Value {
        try withUnsafePointer(to: kept) { try read(r, in: $0, parent: parent, at: t, moment: moment, own: own) }
    }

    /// `read` in the group `parent`'s space, in the link at `kp`, read where it stands.
    func read(_ r: Bingo.Read, in kp: UnsafePointer<Bingo.Kept>, parent: Int?, at t: Double, moment: Bool = false, own: Target? = nil) throws -> Bingo.Value {
        if Scene.isFixed(r.what) { return try readFixed(r, in: kp, own: nil) }
        if r.second != nil { return try readPair(r, in: kp, at: t) }
        if r.what == "travel" || Bingo.routeReaders.contains(r.what) { return try readRoute(r, parent: parent, at: t) }
        let ownRead = r.name.isEmpty && Bingo.ownReaders.contains(r.what)
        if ownRead, own == nil { throw Bingo.Failure(offset: r.offset, expected: Bingo.readsOwnThing(r.what)) }
        let (base, found) = ownRead ? ("", own) : lookup(r.name, copy: r.copy, in: kp)
        guard let x = found else {
            if let k = r.copy {
                let n = copies(of: base)
                if n > 0 { throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` has \(n) copies, 0 to \(n - 1), not \(k)") }
            }
            throw Bingo.Failure(offset: r.offset, expected: unknown(r.name, in: kp))
        }
        // A joint is read off its use's skeleton, which the pass keeps whole.
        if Bingo.jointReaders.contains(r.what) { return try jointValue(r, x, parent: parent, at: t) }
        // An answer of a pose or an outline is kept for the pass, so a thing read by many is worked out once.
        if keepsFrames, Scene.keptReaders.contains(r.what), let memo = PoseMemo.current {
            let key = PoseMemo.ReadKey(scene: ObjectIdentifier(self), what: r.what, thing: x, parent: parent, t: t.bitPattern,
                                       share: r.share?.bitPattern, moment: moment)
            if let known = memo.reads[key] { return known }
            let value = try answer(r, x, actorAt(x), parent: parent, at: t, moment: moment)
            memo.reads[key] = value
            return value
        }
        return try answer(r, x, actorAt(x), parent: parent, at: t, moment: moment)
    }

    /// The readers whose answers a pass keeps: those of a thing's pose and outline.
    static let keptReaders: Set<String> = ["at", "size", "tilt", "along", "heading", "length"]

    /// What the reader `r` of the thing `x`, the actor `target`, gives at `t`, worked out.
    private func answer(_ r: Bingo.Read, _ x: Target, _ tp: UnsafePointer<Actor>, parent: Int?, at t: Double, moment: Bool) throws -> Bingo.Value {
        if Bingo.outlineReaders.contains(r.what) { return try outlineValue(r, x, parent: parent, at: t) }
        switch r.what {
        case "land":
            // On the clock the reader's `t` runs on: the scene's for a reader outside the target's clock (the first
            // pass), the local time for one inside it.
            let target = tp.pointee
            guard let at = readerTime(landing(target), of: target, inParent: parent) else {
                throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` \(readerTimeRefusal(of: target, inParent: parent))")
            }
            return .number(at)
        case "leave":
            let target = tp.pointee
            let gone = target.underClock ? localGone(target) : Scene.gone(target, groups: groups)
            guard gone.isFinite else { throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` never leaves") }
            guard let at = readerTime(gone, of: target, inParent: parent) else {
                throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` \(readerTimeRefusal(of: target, inParent: parent))")
            }
            return .number(at)
        case "size":
            if case .group = x { throw Bingo.Failure(offset: r.offset, expected: Scene.groupHasNoSize(r.name)) }
            if let refusal = inDepthRefusal(r.what, r.name, x) { throw Bingo.Failure(offset: r.offset, expected: refusal) }
        case "at":
            if let refusal = inDepthRefusal(r.what, r.name, x) { throw Bingo.Failure(offset: r.offset, expected: refusal) }
        case "impact", "squash":
            return strikeValue(r.what, x, at: t, impacts: stored?.store.last.impacts, parent: parent)
        case "vel":
            return speedValue(r.what, x, velocity(x, at: t), parent: parent, at: t)
        case "stretch":
            return speedValue(r.what, x, velocity(x, at: t), parent: parent, at: t)
        case "accel", "carry", "rolled":
            if let refusal = inDepthRefusal(r.what, r.name.isEmpty ? label(x) : r.name, x) { throw Bingo.Failure(offset: r.offset, expected: refusal) }
            return speedRead(r.what, x, parent: parent, at: t, acts: false)
        case "world_vel":
            // In the world's axes, y up and z toward the viewer: a thing in depth stands in the frame's own space.
            let v = velocity(x, at: t)
            return .point3(v.x, -v.y, -depthSpeed(x, at: t))
        default:
            break
        }
        if moment, r.what == "at", let j = tp.pointee.simulation {
            let place = simulatedPlace(j, at: t) ?? actsPlace(tp.pointee, t) ?? { let p = restFrame(tp.pointee); return (p.x, p.y) }()
            let q = intoSpace(ofParent: parent, x: place.x, y: place.y, tilt: 0, w: 0, h: 0, at: t)
            return .point(q.x, q.y)
        }
        let p = framePose(tp, t)?.0 ?? restFrame(tp.pointee)
        let (px, py, tilt, w, h) = intoSpace(ofParent: parent, x: p.x, y: p.y, tilt: p.tilt, w: p.w, h: p.h, at: t)
        switch r.what {
        case "at": return .point(px, py)
        case "size": return .point(w, h)
        default: return .number(tilt)
        }
    }

    /// The acts' value of `a`'s `key` at `t`, as a `frame` formula's `pose` reads it, its formulas left out: while it
    /// is not in the frame then, its value where it is written.
    func actsValue(_ a: Actor, key: String, at t: Double) -> Bingo.Value {
        let p = ((try? posed(a, t, strict: false, frames: false)) ?? nil)?.0 ?? Scene.writtenPose(a)
        return given(a, key: key, in: p, at: t)
    }

    /// `a`'s `key` at `t` as a moment reads it: the acts' value then, fed through the key's chain up to its link
    /// `last` (all of it for a `last` past its end), not strictly, so a link that fails leaves the value it was given.
    /// `last` -1 is the acts' value alone, which is what a chain's first link starts from.
    func chainValue(_ a: Actor, key: String, through last: Int, at t: Double) -> Bingo.Value {
        let start = actsValue(a, key: key, at: t)
        guard last >= 0, let chain = a.frame[key], !chain.isEmpty else { return start }
        let upTo = min(last, chain.count - 1)
        let place: Bingo.Value? = key == "at" || !chain.prefix(upTo + 1).contains(where: \.readsPlace)
            ? nil : chainValue(a, key: "at", through: Int.max, at: t)
        return (try? runChain(a, key: key, through: upTo, at: t, from: start, place: place, strict: false, now: false)) ?? start
    }

    /// A place, tilt and size in the frame at `t`, taken into the space of the group `parent` as it stands then, or
    /// at rest while it is not in the frame: by one scale and one turn where that is the group's whole placement,
    /// else through the group's inverse. With no parent, as given.
    func intoSpace(ofParent parent: Int?, x: Double, y: Double, tilt: Double, w: Double, h: Double, at t: Double) -> (x: Double, y: Double, tilt: Double, w: Double, h: Double) {
        var px = x, py = y, tilt = tilt, w = w, h = h
        guard let i = parent else { return (px, py, tilt, w, h) }
        let g = groupPose(i, t)?.0 ?? restFrame(groups[i])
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
        return (px, py, tilt, w, h)
    }

    static func groupHasNoSize(_ name: String) -> String {
        "`\(name)` is a group, which has no size: it is sized by `scale`"
    }

    /// The refusal of an outline reader's thing that gives no outline: a group, a cast member's use, or a kind that is not
    /// drawn by one. `kind` is nil for a group.
    static func hasNoOutline(_ what: String, _ name: String, kind: String?) -> String {
        let thing = kind.map { "a `\($0)`" } ?? "a group or a cast member's use"
        return "`\(what)('\(name)', …)`: `\(name)` is \(thing), which has no outline: a `path`, `rect`, `disc`, `text`, `line`, `arc`, `polygon` or `star` has one, and a shape inside a cast member's use is read as `<use>/<id>`"
    }

    /// The refusal of `at` or `size` of a form, a mesh or a mark on one: each is drawn as its use's skeleton stands in
    /// depth, through the camera, and has no flat place or size of its own that is where it is drawn.
    static func inDepthHasNoPlace(_ what: String, _ name: String, kind: String, part: String) -> String {
        "`\(what)('\(name)')`: `\(name)` is a `\(kind)` drawn in depth, which has no flat \(what == "size" ? "size" : "place"): read where its part is seen with `joint_seen('\(part)')`"
    }

    /// Whether `x` is a form, a mesh or a mark on one that `at`, `size` or `world` cannot read, the refusal's words
    /// where it is: `world` of one is pointed at its part's joint.
    func inDepthRefusal(_ what: String, _ named: @autoclosure () -> String, _ x: Target) -> String? {
        // The name is asked for only where there is a refusal to word: finding a thing's name reads every name.
        var name: String { named() }
        if Scene.flatSpeedReaders.contains(what), isDeep(x) {
            return "`\(what)('\(name)')`: `\(name)` is simulated in depth, and `\(what)` reads a flat thing's motion in the frame"
        }
        guard what == "at" || what == "size" || what == "world" || Scene.flatSpeedReaders.contains(what), case .shape(let n) = x, let place = formPlaces[n], let rig = useRigs[place.use] else { return nil }
        if what == "world" {
            return "`world('\(name)')`: `\(name)` is a `\(actors[n].kind)` drawn in depth, which stands where its part does: read where its part stands with `joint('\(label(.group(rig.parts[place.part])))')`"
        }
        return Scene.inDepthHasNoPlace(what, name, kind: actors[n].kind, part: label(.group(rig.parts[place.part])))
    }

    /// Whether `x` gives an outline an outline reader can measure, the refusal's words where it does not.
    func outlineRefusal(_ what: String, _ name: String, _ x: Target) -> String? {
        guard case .shape(let n) = x else { return Scene.hasNoOutline(what, name, kind: nil) }
        return actors[n].shape is Outlined ? nil : Scene.hasNoOutline(what, name, kind: actors[n].kind)
    }

    /// Shape `n`'s outline in the frame at `t`, measured along its length: as it is drawn then (placed, sized,
    /// tilted, morphed, a typing text's letters so far), or as it stands at rest while it is not in the frame.
    func outlineMeasure(_ n: Int, at t: Double) -> PathMeasure {
        guard keepsFrames, let memo = PoseMemo.current else { return measuredOutline(n, at: t) }
        let key = PoseMemo.MeasureKey(scene: ObjectIdentifier(self), shape: n, t: t.bitPattern)
        if let known = memo.measures[key] { return known }
        let measure = measuredOutline(n, at: t)
        memo.measures[key] = measure
        return measure
    }

    /// `outlineMeasure` worked out.
    private func measuredOutline(_ n: Int, at t: Double) -> PathMeasure {
        if let o = frameOutline(n, t) { return PathMeasure(o.path) }
        let a = actors[n], p = restFrame(a)
        guard let outlined = a.shape as? Outlined else { return PathMeasure(CGMutablePath()) }
        let path = outlined.outline(w: p.w, h: p.h, geometry: lineScale(a, p, t).geometry)
        return PathMeasure(Scene.placed(path, by: p) ?? path)
    }

    /// `along`, `heading` or `length` of `x`'s outline at `t`. A share wraps on an outline whose every subpath is
    /// closed and is held from 0 to 1 on any other, its subpaths run end to end in the order written; the point and
    /// the direction are taken into the space of the group `parent` as `at` and `tilt` are, the direction in degrees,
    /// 0 to the right and 90 down. The length is the outline's in the frame, in px.
    func outlineValue(_ r: Bingo.Read, _ x: Target, parent: Int?, at t: Double) throws -> Bingo.Value {
        if let refusal = outlineRefusal(r.what, r.name, x) { throw Bingo.Failure(offset: r.offset, expected: refusal) }
        guard case .shape(let n) = x else { return .number(0) }
        let measure = outlineMeasure(n, at: t)
        if r.what == "length" { return .number(measure.length) }
        var f = r.share ?? 0
        let closed = !measure.subpaths.isEmpty && measure.subpaths.allSatisfy(\.closed)
        f = closed ? f - f.rounded(.down) : min(max(f, 0), 1)
        let (q, angle) = measure.locate(f * measure.length)
        let s = intoSpace(ofParent: parent, x: Double(q.x), y: Double(q.y), tilt: angle * 180 / .pi, w: 0, h: 0, at: t)
        return r.what == "along" ? .point(s.x, s.y) : .number(s.tilt)
    }

    /// How fast `x` moves at `t` in the frame, in px/s: a simulated thing handed over by then from the bake, any
    /// other as `movingVelocity` has it.
    func velocity(_ x: Target, at t: Double) -> (x: Double, y: Double) {
        let a = actor(x)
        if let j = a.simulation, let v = simulatedVelocity(j, at: t) { return v }
        return movingVelocity(a, at: t)
    }

    /// What `vel` or `stretch` gives of `x` going at `v` in the frame: `vel` the pair taken into the space of the
    /// group `parent`, by the group's mapping less its origin, since a velocity has no place; `stretch` the share
    /// its material lengthens by at that speed in the frame, where its size is seen, 0 for a thing with no material.
    func speedValue(_ what: String, _ x: Target, _ v: (x: Double, y: Double), parent: Int?, at t: Double) -> Bingo.Value {
        if what == "stretch" { return .number(Stretch.share(give: materialNumbers(of: x)?.give ?? 0, speed: hypot(v.x, v.y))) }
        let o = intoSpace(ofParent: parent, x: 0, y: 0, tilt: 0, w: 0, h: 0, at: t)
        let q = intoSpace(ofParent: parent, x: v.x, y: v.y, tilt: 0, w: 0, h: 0, at: t)
        return .point(q.x - o.x, q.y - o.y)
    }

    /// How fast `a` moves at `t` in the frame, in px/s: its place a short step ago against its place now, both poses
    /// at or before `t`. A simulated thing not yet handed over by its acts is read over one step of the simulation's
    /// rate, as the handover reads it; any other over `Stretch.step`, whatever the movie's rate, and (0, 0) while it
    /// is not in the frame. With `acts`, its place is its acts' alone under the groups above it, none of its own
    /// `frame` formulas worked out, which is how a thing reads its own speed.
    func movingVelocity(_ a: Actor, at t: Double, acts: Bool = false) -> (x: Double, y: Double) {
        let rate = a.simulation != nil ? Double(physics.rate) : 1 / Stretch.step
        func place(_ t: Double) -> (x: Double, y: Double)? {
            a.simulation != nil || acts ? actsPlace(a, t) : framePose(a, t).map { ($0.0.x, $0.0.y) }
        }
        guard let now = place(t), let was = place(t - 1 / rate) else { return (0, 0) }
        return ((now.x - was.x) * rate, (now.y - was.y) * rate)
    }

    /// The things a read whose copy reads a `sum`'s index reaches, for the loop check. The copy is first worked out
    /// with every index at 0, so a copy that reads `t`, `pose` or a reader is refused as any copy that does is. A copy
    /// that is the index itself reads copies 0 to `count - 1`, its count worked out when the file is read; any other
    /// copy of an index, or a count known only in a frame, reads every copy of the name. A name with no copies is
    /// refused as an unknown name is, and `size` of a group as it is for any copy; `land` and `leave` read no pose, so
    /// they reach nothing.
    func totalReads(_ what: String, _ name: String, copy: Bingo.Expression, over: Bingo.Over, for kept: borrowing Bingo.Kept) throws -> [Target] {
        do {
            _ = try Bingo.evaluate(copy, in: kept.scope, binding: zip(over.slots, over.indices).map { (slot: $0, name: $1, value: Bingo.Value.number(0)) })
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
        if let refusal = targets.lazy.compactMap({ self.inDepthRefusal(what, name, $0) }).first {
            throw LivenError("`\(kept.path)`: \(refusal)")
        }
        if Bingo.outlineReaders.contains(what), let refusal = targets.lazy.compactMap({ self.outlineRefusal(what, name, $0) }).first {
            throw LivenError("`\(kept.path)`: \(refusal)")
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

    /// The things a read in `kept` reaches, as the scene is read: a name no thing has is refused, as is `size` of a
    /// group and a copy worked out from what is known only in a frame. A copy that is no whole number from 0, or past
    /// the copies, reaches nothing here; a frame that makes the read refuses it. `land` and `leave` reach their
    /// thing, though they read no pose.
    func reached(_ r: Bingo.Call, for kept: borrowing Bingo.Kept) throws -> [Target] {
        try reached(r, for: kept, own: nil)
    }

    /// `reached(_:for:)` of a formula on `own`: a speed or strike reader given no name reaches `own`, the thing the
    /// formula is on, and is refused where the formula is on none (a camera's, a step's, a reach's or a look's, or a
    /// `with` param's).
    func reached(_ r: Bingo.Call, for kept: borrowing Bingo.Kept, own: Target?) throws -> [Target] {
        if r.name.isEmpty, Bingo.ownReaders.contains(r.what) {
            guard let own else { throw LivenError("`\(kept.path)` is `\(kept.text)`: \(Bingo.readsOwnThing(r.what))") }
            if let refusal = inDepthRefusal(r.what, label(own), own) { throw LivenError("`\(kept.path)`: \(refusal)") }
            return [own]
        }
        // A copy that reads a `sum`'s index reads each copy the index runs over.
        if let over = r.over { return try totalReads(r.what, r.name, copy: r.copy!, over: over, for: kept) }
        var k: Int?
        if let e = r.copy {
            let v: Bingo.Value
            do {
                v = try Bingo.evaluate(e, in: kept.scope)
            } catch let f as Bingo.Failure {
                throw LivenError("`\(kept.path)` is `\(kept.text)`: the copy `\(r.what)` reads is worked out when the file is read: \(f)")
            }
            guard case .number(let d) = v, d >= 0, d == d.rounded(), d < 1e9 else { return [] }
            k = Int(d)
        }
        let (base, found) = lookup(r.name, copy: k, for: kept)
        guard let target = found else {
            if k != nil, copies(of: base) > 0 { return [] }
            throw LivenError("`\(kept.path)`: `\(r.what)('\(r.name)')`: \(unknown(r.name, for: kept))")
        }
        if r.what == "size", case .group = target {
            throw LivenError("`\(kept.path)`: `size('\(r.name)')`: \(Scene.groupHasNoSize(r.name))")
        }
        if let refusal = inDepthRefusal(r.what, r.name, target) { throw LivenError("`\(kept.path)`: \(refusal)") }
        if r.what == "world_vel", !isDeep(target) {
            throw LivenError("`\(kept.path)`: `world_vel('\(r.name)')`: `\(r.name)` is not simulated in depth, so it has no speed in the world: `world_vel` reads a thing whose `physics` says `depth = true`, and `vel('\(r.name)')` reads a flat thing's speed")
        }
        // A joint is worked out with its use's whole skeleton, so its read reaches every part and the use.
        if Bingo.jointReaders.contains(r.what) {
            // Where a thing stands in the world is its joint for a part or a use in depth, and else its own place.
            if r.what == "world", jointReach(target) == nil { return [target] }
            guard let all = jointReach(target) else { throw LivenError("`\(kept.path)`: \(Scene.noJoint(r.what, r.name))") }
            return all
        }
        if Bingo.outlineReaders.contains(r.what), let refusal = outlineRefusal(r.what, r.name, target) {
            throw LivenError("`\(kept.path)`: \(refusal)")
        }
        return [target]
    }

    /// The things each thing's `frame` formulas read, checking each read as the scene is read: a name no thing has,
    /// `size` of a group, a copy worked out from what is known only in a frame, and a `hit` or `overlaps` of things
    /// that cannot touch are refused. When a thing lands or leaves comes from its acts, so `land` and `leave` read
    /// nothing. For the loop check (`bake` false), `hit` and a simulated thing's `vel` read the bake's record and no
    /// pose, so they read nothing either; for the check across the bake's edge (`bake` true) they read the thing,
    /// since what they give is worked out from the simulation.
    /// A read made in a moment, `ago` or `at_time`, is a read like any other, except, for the loop check, a simulated
    /// thing's `at` or `vel`: the bake answers that with none of the thing's formulas worked out, so it reads only
    /// what the thing's acts' place is worked out from, its group, the shapes it is built from and those it travels
    /// along (`dependencies` with no reads).
    func frameReads(bake: Bool) throws -> [Target: [Target]] {
        try readEdges(bake: bake).reads
    }

    /// `frameReads`, and beside it each read edge `[x, y]` that only reads made in a moment give.
    func readEdges(bake: Bool) throws -> (reads: [Target: [Target]], moments: Set<[Target]>) {
        // The framed things in order, groups first, then their reads worked out across the cores in pieces, each
        // stopping at its first refusal; the pieces are gathered in order, so the reads are made as one thread makes
        // them and the refusal thrown is the first in that order.
        let things = (groups.indices.map { Target.group($0) } + actors.indices.map { Target.shape($0) }).filter(framed)
        let workers = Cores.workers
        let split = workers > 1 && (things.count >= Scene.readsFloor || Cores.ignoresFloors) ? workers : 1
        let pieces = split > 1 ? min(things.count, split * 8) : 1
        let done = Cores.each(pieces, workers: split) { c -> (read: [ThingReads], refused: Error?) in
            var read: [ThingReads] = []
            for k in (c * things.count / pieces) ..< ((c + 1) * things.count / pieces) {
                do { read.append(try thingReads(things[k], bake: bake)) } catch { return (read, error) }
            }
            return (read, nil)
        }
        var reads: [Target: [Target]] = [:]
        var now = Set<[Target]>(), then = Set<[Target]>()
        for piece in done {
            for t in piece.read {
                if let edges = t.edges { reads[t.thing] = edges }
                for y in t.now { now.insert([t.thing, y]) }
                for y in t.then { then.insert([t.thing, y]) }
            }
            if let refused = piece.refused { throw refused }
        }
        return (reads, then.subtracting(now))
    }

    /// What one framed thing's formulas read: its read edges, nil where no read was kept, and the things read now
    /// and in a moment, each as often as a read gives it.
    struct ThingReads {
        let thing: Target
        let edges: [Target]?
        let now: [Target]
        let then: [Target]
    }

    /// `readEdges` of one framed thing `x`, which reads the scene and writes nothing, so it runs on any worker.
    func thingReads(_ x: Target, bake: Bool) throws -> ThingReads {
        var edges: [Target]?
        var now: [Target] = [], then: [Target] = []
        let a = actor(x)
        // A thing's own formulas are on it, so a reader given no name reads it; a param's formula is on none.
        var formulas = Scene.frameOrder(a.frame).flatMap(\.chain).map { (kept: $0, own: Optional(x)) }
        // A formula that reads a param its use moves reads, as its own, what the param's formula reads.
        if let use = a.paramUse {
            let read = Set(formulas.flatMap(\.kept.params))
            formulas += read.sorted().compactMap { paramTracks[use]?[$0]?.formula }.map { (kept: $0, own: nil) }
        }
        for (kept, own) in formulas {
            let calls = kept.reads()
            try checkPairs(calls, for: kept)
            for r in calls {
                var targets = try reached(r, for: kept, own: own)
                if r.what == "land" || r.what == "leave" { continue }
                if !bake, r.what == "hit" { continue }
                // A strike is read off the bake's record or the thing's acts and no pose; an act's is taken into
                // the frame through the group the thing is written in, so that group is what it reads.
                if !bake, Bingo.strikeReaders.contains(r.what) {
                    targets = targets.compactMap { y in actStrikes[y] == nil ? nil : actor(y).parent.map(Target.group) }
                }
                if !bake, r.moment, r.what == "at" || Bingo.velReaders.contains(r.what) {
                    targets = targets.flatMap { y in actor(y).simulation == nil ? [y] : dependencies(y, reads: [:]).map(\.thing) }
                } else if !bake, Bingo.velReaders.contains(r.what) {
                    targets.removeAll { actor($0).simulation != nil }
                    // A thing's own speed is its acts', read with none of its formulas: it reads what its
                    // acts' place is worked out from and not itself.
                    if Bingo.speedReaders.contains(r.what) {
                        targets = targets.flatMap { y in y == x ? dependencies(y, reads: [:]).map(\.thing) : [y] }
                    }
                }
                if edges == nil { edges = [] }
                edges!.append(contentsOf: targets)
                if r.moment { then += targets } else { now += targets }
            }
        }
        return ThingReads(thing: x, edges: edges, now: now, then: then)
    }

    /// Refuses, when the scene is read, a `frame` read `frameReads` refuses, and a loop of things that passes
    /// through a read: each thing's pose would be worked out from its own. A loop through a read made in a moment is
    /// a thing reading its own past, which has no end either, and the refusal says so.
    /// Gives the read edges it checked (`readEdges(bake: false).reads`).
    @discardableResult
    func checkReads() throws -> [Target: [Target]] {
        let (reads, moments) = try readEdges(bake: false)
        let things = groups.indices.map { Target.group($0) } + actors.indices.map { Target.shape($0) }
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
                var inMoment = moments.contains([x, y]), from = y
                for s in steps {
                    text += ", which \(s.how) `\(label(s.to))`"
                    if s.how == "reads", moments.contains([from, s.to]) { inMoment = true }
                    from = s.to
                }
                let moment = inMoment ? ", at any moment: only a simulated thing's earlier place, which the bake keeps, may be read by itself" : ""
                throw LivenError("\(text): a thing cannot read itself, through others or not\(moment)")
            }
        }
        return reads
    }

    /// Refuses, when the scene is read, every read the bake makes of a thing whose pose is worked out from the
    /// simulation, naming both: the bake would read what it is still making. The bake reads a simulated thing's own
    /// state, which is always allowed, and else a step formula's readers, a spring's thing, the groups a simulated
    /// thing is in, a thing that pushes, and what a colliding simulated thing's own `frame.size` reads, where a
    /// simulated thing is refused too, since its body's size would be worked out from the bake mid-bake. A thing's
    /// pose is worked out from the simulation when it reads a simulated thing, or is in, is built from, travels along
    /// or reads such a thing, through any number of others.
    func checkPhysicsReads() throws {
        guard let simulation else { return }
        let reads = try frameReads(bake: true)
        let things = groups.indices.map { Target.group($0) } + actors.indices.map { Target.shape($0) }
        // Each dependency `u → v` turned about, so a walk from the simulated things finds every `u` worked out from
        // one, with the step it came by.
        var back: [Target: [(thing: Target, how: String)]] = [:]
        for u in things { for (v, how) in dependencies(u, reads: reads) { back[v, default: []].append((u, how)) } }
        var came: [Target: (to: Target, how: String)] = [:]
        var queue = simulation.things.map(\.target)
        var seen = Set(queue)
        while !queue.isEmpty {
            let v = queue.removeFirst()
            for (u, how) in back[v] ?? [] where !seen.contains(u) {
                seen.insert(u)
                // A simulated thing's place is the bake's own state, so it is not worked out from another's.
                guard actor(u).simulation == nil else { continue }
                came[u] = (v, how)
                queue.append(u)
            }
        }
        func why(_ y: Target) -> String? {
            guard came[y] != nil else { return nil }
            var text = "`\(label(y))`", at = y, first = true
            while let step = came[at] {
                text += first ? " \(step.how) `\(label(step.to))`" : ", which \(step.how) `\(label(step.to))`"
                first = false
                at = step.to
            }
            return "whose pose is worked out from the simulation (\(text))"
        }
        let rule = "a simulation reads only things moved by their acts"
        func check(_ who: String, _ y: Target, at path: String) throws {
            guard let because = why(y) else { return }
            throw LivenError("`\(path)`: \(who) `\(label(y))`, \(because): \(rule)")
        }
        for thing in simulation.things {
            let x = thing.target, me = "`\(label(x))` is simulated and"
            for key in thing.physics.step.keys.sorted() {
                let kept = thing.physics.step[key]!
                for r in kept.reads() where r.what != "land" && r.what != "leave" && r.what != "hit" {
                    for y in try reached(r, for: kept) {
                        guard Bingo.strikeReaders.contains(r.what) else { try check("\(me) reads", y, at: kept.path); continue }
                        // An act's strike is taken into the frame through the groups above the thing it struck.
                        var up = actStrikes[y] == nil ? nil : actor(y).parent
                        while let i = up {
                            try check("\(me) reads a strike of a thing in", .group(i), at: kept.path)
                            up = groups[i].parent
                        }
                    }
                }
            }
            for (n, spring) in thing.physics.springs.enumerated() {
                guard let y = spring.target else { continue }
                let path = "\(label(x)).physics.spring\(thing.physics.springs.count > 1 ? "[\(n)]" : "").to"
                try check("\(me) pulled toward", y, at: path)
            }
            var up = actor(x).parent
            while let i = up {
                try check("\(me) is in", .group(i), at: "\(label(x)).physics")
                up = groups[i].parent
            }
            // Every link of a colliding body's size chain is checked, each under its own address.
            for kept in thing.physics.collide != nil ? actor(x).frame["size"] ?? [] : [] {
                for r in kept.reads() where r.what != "land" && r.what != "leave" {
                    for y in try reached(r, for: kept, own: x) {
                        if actor(y).simulation != nil {
                            throw LivenError("`\(kept.path)`: `\(label(x))` collides and its size reads `\(label(y))`, which is simulated: a body's size is not worked out from the simulation that moves it")
                        }
                        try check("`\(label(x))` collides and its size reads", y, at: kept.path)
                    }
                }
            }
        }
        for y in simulation.pushers {
            guard let because = why(y) else { continue }
            throw LivenError("`\(label(y)).physics`: `\(label(y))` pushes the simulated things, \(because): \(rule)")
        }
    }
}
