import Foundation

/// A group's or a cast member use's `clock`: the time everything inside it runs on, worked out from the time the group
/// stands in. A table of `start`, `span`, `mode`, `count` and `speed`, or a formula of `t` that gives the local
/// time outright. The group's own acts run on the time outside it; its clock is its children's, at every depth.
struct Clock {
    enum Mode: String {
        case once, loop, pingPong = "ping-pong", hold
    }

    var mode: Mode = .once
    /// The outer time at which local time is 0.
    var start = 0.0
    /// The local seconds one pass plays; nil until the scene fills a default, and nil where nothing ends.
    var span: Double?
    /// How many passes a `loop` or `ping-pong` plays; nil is to the scene's end.
    var count: Int?
    /// Local seconds per outer second; negative plays backward.
    var speed = 1.0
    /// The formula form: the local time given outright, worked out with `t` the outer time.
    var formula: Bingo.Kept?
    /// How a refusal names the group it is on: `group.spinner`, `shape[3]`.
    var path: String

    /// Whether this clock is the formula form, whose times do not map back.
    var isFormula: Bool { formula != nil }

    /// The `clock` of `t`, a group's or a cast member use's table; nil where it writes none. `time` reads `start` as an
    /// act's time is read, so a beat and an offset work.
    static func read(_ t: Table, path: String, time: (Table, String) throws -> Double?) throws -> Clock? {
        guard let raw = t.values["clock"] else { return nil }
        if let formula = raw as? Bingo.Kept {
            if !formula.reads().isEmpty || formula.readsPose || formula.readsPlace || formula.readsMoment {
                throw LivenError("`\(path).clock` is `\(formula.text)`: a clock reads `t` and the file's names, never a thing (a thing's time would be worked out from itself)")
            }
            return Clock(formula: formula, path: path)
        }
        guard raw is [String: Any], let c = try t.table("clock") else {
            throw LivenError("`\(path).clock` is \(BingoValues.shown(raw)): it is a table of `start`, `span`, `mode`, `count` and `speed`, as `clock = { start = 0.9, mode = \"loop\" }`, or a formula, as `clock = \"= t * 2\"`")
        }
        try c.only(["start", "span", "mode", "count", "speed"])
        var clock = Clock(path: path)
        clock.start = try time(c, "start") ?? 0
        if let m = try c.string("mode") {
            guard let mode = Mode(rawValue: m) else {
                throw LivenError("\(c.here("mode")) is `\(m)`: it is once, loop, ping-pong or hold")
            }
            clock.mode = mode
        }
        if c.has("span") {
            guard let s = Table.double(c.values["span"]), s >= Clock.leastSpan, s.isFinite else {
                throw LivenError("`\(path).clock.span` is a time of at least 0.001, the local seconds one pass plays")
            }
            clock.span = s
        }
        if let v = c.values["count"] {
            guard let n = Table.double(v), n == n.rounded(), n >= 1, n <= 1_000_000 else {
                throw LivenError("\(c.here("count")) is a whole number, at least 1: how many passes a loop or a ping-pong plays")
            }
            guard clock.mode == .loop || clock.mode == .pingPong else {
                throw LivenError("`\(path).clock.count` is for `loop` and `ping-pong`; a `once` or a `hold` plays one pass")
            }
            clock.count = Int(n)
        }
        if c.has("speed") {
            guard let k = Table.double(c.values["speed"]), k.isFinite else {
                throw LivenError("\(c.here("speed")) is a number: local seconds per outer second, negative to play backward")
            }
            clock.speed = k
        }
        return clock
    }

    /// Whether the mode or speed reads `span`: every mode but a forward `once` does.
    var needsSpan: Bool { formula == nil && (mode != .once || speed < 0) }

    /// The least span a pass may have, a thousandth of a second: a shorter one repeats faster than any frame.
    static let leastSpan = 0.001

    /// How near a pass's start, in local seconds, a time is that start: a frame time a hair short of a seam, as
    /// `0.3 / 0.1` gives, is the next pass's first moment, not the last one's end.
    static let seam = 1e-6

    /// The pass local time `e` (from `start`, past 0) falls in, from 0, and how far into it, for a span `S` above 0:
    /// a time within `seam` of a pass's start is that start. The pass is a whole `Double`, never converted, so no
    /// span and no time can trap.
    static func pass(_ e: Double, _ S: Double) -> (leg: Double, x: Double) {
        var leg = (e / S).rounded(.down)
        if (leg + 1) * S - e <= seam { leg += 1 }
        return (leg, max(0, e - leg * S))
    }

    /// Whether pass `leg` is odd, the return leg of a ping-pong.
    static func odd(_ leg: Double) -> Bool { leg.truncatingRemainder(dividingBy: 2) == 1 }

    /// The local time at outer time `outer`, for the keyed form. `once` is unbounded on both sides, so a cast member written
    /// from 0 plays its run-up before `start`; `hold` stays on the last moment; a `loop` or `ping-pong` plays its
    /// run-up as `once` does, then repeats, each ping-pong leg a pass, and after `count` passes holds the last
    /// pass's final moment. A forward clock of speed 1 gives `outer - start` exactly.
    func local(_ outer: Double) -> Double {
        let k = speed
        let e = (outer - start) * abs(k)
        let S = span ?? 0
        func dir(_ x: Double) -> Double { k >= 0 ? x : S - x }
        switch mode {
        case .once:
            return dir(e)
        case .hold:
            return dir(min(e, S))
        case .loop:
            if e < 0 || S <= 0 { return dir(e) }
            let (leg, x) = Clock.pass(e, S)
            if let c = count, leg >= Double(c) { return dir(S) }
            return dir(x)
        case .pingPong:
            if e < 0 || S <= 0 { return dir(e) }
            var (leg, x) = Clock.pass(e, S)
            if let c = count, leg >= Double(c) { return dir((c - 1) % 2 == 1 ? 0 : S) }
            if Clock.odd(leg) { x = S - x }
            return dir(x)
        }
    }

    /// How fast local time runs at outer time `outer`, local seconds per outer second: the speed, turned on a
    /// ping-pong's return leg; for a formula, the slope the formula gives there. A held or finished clock keeps its
    /// speed, so a moment back from a held one is a moment back on the line it stopped on.
    func rate(_ outer: Double) -> Double {
        if formula != nil {
            // A formula that jumps, as a loop written `t - floor(t)` does at each seam, has a slope on one side of the
            // jump only: the gentler of the two one-sided slopes is the line it runs on, never the jump.
            let h = 1e-3, now = time(outer)
            let ahead = (time(outer + h) - now) / h, behind = (now - time(outer - h)) / h
            let r = abs(ahead) <= abs(behind) ? ahead : behind
            return r.isFinite ? r : 0
        }
        guard mode == .pingPong, let S = span, S > 0 else { return speed }
        let e = (outer - start) * abs(speed)
        guard e >= 0 else { return speed }
        let leg = Clock.pass(e, S).leg
        if let c = count, leg >= Double(c) { return speed }
        return Clock.odd(leg) ? -speed : speed
    }

    /// The local time at outer time `outer`: the keyed form's `local`, or the formula worked out with `t = outer`,
    /// which leaves the outer time where it fails or gives no number (the scene's read refused that already).
    func time(_ outer: Double) -> Double {
        guard let formula else { return local(outer) }
        if let v = try? formula.evaluate(t: outer, pose: nil, read: { _ in throw LivenError("a clock reads no thing") }, strict: false),
           case .number(let d) = v {
            return d
        }
        return outer
    }

    /// The outer time of local time `x` on the first pass; nil for a formula or a clock that stands still.
    func firstPass(_ x: Double) -> Double? {
        guard formula == nil, speed != 0 else { return nil }
        if speed > 0 { return start + x / speed }
        return start + ((span ?? 0) - x) / abs(speed)
    }

    /// The outer time at which a thing that leaves at local `g` has left for good: finite only for a forward `once`,
    /// a forward `hold` or a finished forward `loop`, or a ping-pong whose last leg runs forward, when the leaving
    /// falls within the span; infinite otherwise, and for a formula.
    func forGood(_ g: Double) -> Double {
        guard g.isFinite, formula == nil, speed > 0 else { return .infinity }
        switch mode {
        case .once:
            return start + g / speed
        case .hold:
            guard let S = span, g <= S else { return .infinity }
            return start + g / speed
        case .loop:
            guard let c = count, let S = span, g <= S else { return .infinity }
            return start + (Double(c - 1) * S + g) / speed
        case .pingPong:
            guard let c = count, c % 2 == 1, let S = span, g <= S else { return .infinity }
            return start + (Double(c - 1) * S + g) / speed
        }
    }

    /// The first pass as a line, `local = rate * outer + offset`; nil for a formula or a clock that stands still.
    var linear: (rate: Double, offset: Double)? {
        guard formula == nil, speed != 0 else { return nil }
        if speed > 0 { return (speed, -start * speed) }
        return (speed, (span ?? 0) + start * abs(speed))
    }

    /// Why a simulated thing may not run under this clock, in the words of the refusal; nil for a keyed `once` with
    /// a positive `speed`, the one clock whose first pass is the whole of its time.
    var unsimulable: String? {
        if formula != nil { return "is a formula" }
        if speed == 0 { return "stands still" }
        if speed < 0 { return "runs backward" }
        switch mode {
        case .once: return nil
        case .loop: return "loops"
        case .pingPong: return "plays ping-pong"
        case .hold: return "holds"
        }
    }

    /// Why a local time on this clock has no one outer time, in the words of a reader's refusal; nil where it has.
    var unmappable: String? {
        if formula != nil { return "runs on a clock given by a formula, whose times do not map back to the movie's" }
        if speed == 0 { return "runs on a clock that stands still, whose times do not map back to the movie's" }
        return nil
    }

    /// The line the scene's summary gives a clocked group.
    var summary: String {
        guard formula == nil else { return "clock by formula" }
        func s(_ x: Double) -> String { String(format: "%.2f", x) }
        var out = "clock \(mode.rawValue) from \(s(start)) s"
        if let span { out += ", span \(s(span)) s" }
        if let count { out += ", \(count) passes" }
        if speed != 1 { out += ", speed \(CastMembers.written(speed))" }
        return out
    }

    /// The movie's time `t` as the time a thing whose parent is `parent` runs on, with how fast that time runs: `t`
    /// through each clock above, outermost first. Nil where one of them is no forward `once`, the one clock whose
    /// first pass is the whole of its time, so a moment of the movie's is one moment of the thing's.
    static func local(_ t: Double, above parent: Int?, groups: [Scene.Actor]) -> (time: Double, rate: Double)? {
        var clocks: [Clock] = [], up = parent, steps = 0
        while let i = up, steps <= groups.count {
            if let c = groups[i].clock { clocks.append(c) }
            up = groups[i].parent
            steps += 1
        }
        var time = t, rate = 1.0
        for c in clocks.reversed() {
            guard c.unsimulable == nil else { return nil }
            time = (time - c.start) * c.speed
            rate *= c.speed
        }
        return (time, rate)
    }

    /// Sets each thing's `underClock` and `pace`, fills each keyed clock's default span, innermost first, and refuses
    /// a clock whose mode needs a span that nothing inside gives. Static over the arrays, because `Scene.init` calls it
    /// before the scene is whole.
    static func resolve(groups: inout [Scene.Actor], actors: inout [Scene.Actor], groupLabels: [String], shapeLabels: [String]) throws {
        guard groups.contains(where: { $0.clock != nil }) else { return }
        /// The nearest clocked group at or above `p`.
        func nearest(_ p: Int?) -> Int? {
            var up = p, steps = 0
            while let i = up, steps <= groups.count {
                if groups[i].clock != nil { return i }
                up = groups[i].parent
                steps += 1
            }
            return nil
        }
        /// Whether a clocked group is above `p`, and the product of the keyed clocks' speeds there.
        func above(_ p: Int?) -> (under: Bool, pace: Double) {
            var up = p, under = false, pace = 1.0, steps = 0
            while let i = up, steps <= groups.count {
                if let c = groups[i].clock {
                    under = true
                    if c.formula == nil { pace *= c.speed }
                }
                up = groups[i].parent
                steps += 1
            }
            return (under, pace)
        }
        for i in groups.indices {
            (groups[i].underClock, groups[i].pace) = above(groups[i].parent)
        }
        for n in actors.indices {
            (actors[n].underClock, actors[n].pace) = above(actors[n].parent)
        }
        func depth(_ i: Int) -> Int {
            var d = 0, up = groups[i].parent
            while let g = up, d <= groups.count { d += 1; up = groups[g].parent }
            return d
        }
        let clocked = groups.indices.filter { groups[$0].clock != nil }.sorted { depth($0) > depth($1) }
        for i in clocked where groups[i].clock!.formula == nil && groups[i].clock!.span == nil {
            var last: Double?
            func take(_ x: Double) { if x.isFinite { last = max(last ?? x, x) } }
            for a in actors where nearest(a.parent) == i {
                for s in Scene.actSpans(a) { take(s.end) }
            }
            for (j, g) in groups.enumerated() where j != i && nearest(g.parent) == i {
                for s in Scene.actSpans(g) { take(s.end) }
                if let inner = g.clock, let span = inner.span { take(inner.forGood(span)) }
            }
            if let last, last > 0 { groups[i].clock!.span = last }
        }
        for i in clocked {
            let c = groups[i].clock!
            if c.needsSpan, (c.span ?? 0) <= 0 {
                throw LivenError("`\(c.path).clock` needs `span`: nothing inside has an act that ends, so there is no pass to repeat")
            }
            if c.needsSpan, let s = c.span, s < Clock.leastSpan {
                throw LivenError("`\(c.path).clock`'s pass is \(s) s, what is inside lasts: a pass is at least 0.001 s, so give `span`")
            }
        }
        // A go's times are the scene's, on the ruler: under a loop its move would repeat each pass, which a state
        // never means. Under a forward `once`, a shot's clock among them, the moment is one moment of the thing's
        // own time, and the go's move was made there (`Clock.local`).
        for (things, labels) in [(groups, groupLabels), (actors, shapeLabels)] {
            for (n, a) in things.enumerated() where a.underClock {
                guard let use = a.moves.lazy.compactMap(\.state).first else { continue }
                var up = a.parent, steps = 0, found: Int?
                while let i = up, steps <= groups.count, found == nil {
                    if groups[i].clock?.unsimulable != nil { found = i }
                    up = groups[i].parent
                    steps += 1
                }
                guard let g = found else { continue }
                let label = n < labels.count ? labels[n] : a.name
                throw LivenError("the `go` to `\(use.state)` changes `\(label)`, which runs on `\(groups[g].clock!.path)`'s clock: a state's change is on the movie's time; give the thing its own acts")
            }
        }
        // A bake runs one way, from one handover: only a forward `once` maps the local motion onto the scene's line.
        for (things, labels) in [(groups, groupLabels), (actors, shapeLabels)] {
            for (n, a) in things.enumerated() where a.underClock && a.physics?.simulated == true {
                let label = n < labels.count ? labels[n] : a.name
                var up = a.parent, steps = 0
                while let i = up, steps <= groups.count {
                    if let c = groups[i].clock, let why = c.unsimulable {
                        throw LivenError("`\(label)` is simulated, and `\(c.path)`'s clock \(why): a simulation runs one way, so a simulated thing may only be under a `once` clock with a positive `speed`")
                    }
                    up = groups[i].parent
                    steps += 1
                }
                if a.pace != 1, !(a.physics?.step.isEmpty ?? true), let g = nearest(a.parent) {
                    throw LivenError("`\(label)`'s `physics.step` works in the movie's seconds, so it cannot run under `\(groups[g].clock!.path)`'s clock at speed \(CastMembers.written(a.pace))")
                }
            }
        }
        for i in groups.indices where groups[i].underClock && groups[i].physics?.simulated == true {
            if let from = groups[i].physics?.from, let s = Scene.firstPassScene(from, for: groups[i], groups: groups) {
                groups[i].physics!.from = s
            }
            if let until = groups[i].physics?.until, let s = Scene.firstPassScene(until, for: groups[i], groups: groups) {
                groups[i].physics!.until = s
            }
        }
        for n in actors.indices where actors[n].underClock && actors[n].physics?.simulated == true {
            if let from = actors[n].physics?.from, let s = Scene.firstPassScene(from, for: actors[n], groups: groups) {
                actors[n].physics!.from = s
            }
            if let until = actors[n].physics?.until, let s = Scene.firstPassScene(until, for: actors[n], groups: groups) {
                actors[n].physics!.until = s
            }
        }
    }
}

extension Scene {
    /// The time `a`'s own acts run on at scene time `t`: every clock of the groups above it applied, outermost first.
    /// A thing under no clock has `t` back untouched, with no arithmetic, so it draws byte for byte as before.
    func ownTime(_ a: Actor, _ t: Double) -> Double {
        guard a.underClock else { return t }
        return timeThrough(a.parent, t, depth: 0)
    }

    /// `ownTime` of the actor at `ap`, read where it stands.
    func ownTime(_ ap: UnsafePointer<Actor>, _ t: Double) -> Double {
        guard ap.pointee.underClock else { return t }
        return timeThrough(ap.pointee.parent, t, depth: 0)
    }

    /// Scene time `t` through the clocks of `group` and every group above it, outermost first, walked up and back by
    /// the stack so it makes nothing: it is asked for every formula of a clocked thing in every frame.
    private func timeThrough(_ group: Int?, _ t: Double, depth: Int) -> Double {
        guard let i = group, depth <= groups.count else { return t }
        let g = groupAt(i)
        let outer = timeThrough(g.pointee.parent, t, depth: depth + 1)
        return g.pointee.clock.map { $0.time(outer) } ?? outer
    }

    /// The time the things inside `groups[i]` run on at scene time `t`: its clock applied to its own time.
    func innerTime(_ i: Int, _ t: Double) -> Double {
        let g = groupAt(i)
        let own = ownTime(g, t)
        return g.pointee.clock.map { $0.time(own) } ?? own
    }

    /// The scene time of local moment `u` for a thing that stands at local `lt` at scene time `t`: the line local time
    /// runs on through now, at the rate every clock above it runs at now (its speed, turned on a ping-pong's return,
    /// or a formula's slope), so a moment a pass back is a scene moment a pass back, and on a clock running backward a
    /// moment back is a scene moment ahead. A clock that stands still maps every moment to now. `ago` and `echo` both
    /// look back through it. Called only for a thing under a clock.
    func sceneMoment(_ a: Actor, local u: Double, t: Double, lt: Double) -> Double {
        let r = localRate(a, t)
        return r == 0 ? t : t + (u - lt) / r
    }

    /// How fast `a`'s own time runs at scene time `t`, its seconds per scene second: the rates of every clock above
    /// it, each read at the time it is handed.
    func localRate(_ a: Actor, _ t: Double) -> Double {
        var chain: [Int] = []
        var up = a.parent
        while let i = up, chain.count <= groups.count {
            if groups[i].clock != nil { chain.append(i) }
            up = groups[i].parent
        }
        var x = t, r = 1.0
        for i in chain.reversed() {
            let c = groups[i].clock!
            r *= c.rate(x)
            x = c.time(x)
        }
        return r
    }

    /// The scene time of `a`'s local time `local` on the first pass of every clock above it; nil where one is a
    /// formula or stands still.
    func firstPassScene(_ local: Double, for a: Actor) -> Double? {
        Scene.firstPassScene(local, for: a, groups: groups)
    }

    /// `firstPassScene` handed the groups, for `Clock.resolve`, which runs before the scene is whole.
    static func firstPassScene(_ local: Double, for a: Actor, groups: [Actor]) -> Double? {
        var x = local
        var up = a.parent, steps = 0
        while let i = up, steps <= groups.count {
            if let c = groups[i].clock {
                guard let outer = c.firstPass(x) else { return nil }
                x = outer
            }
            up = groups[i].parent
            steps += 1
        }
        return x
    }

    /// When `a` leaves within its own time domain: its own leaving and its groups' up to, not including, the nearest
    /// clocked group, all on the one clock its acts run on. With no clock above it, `Scene.gone`.
    func localGone(_ a: Actor) -> Double {
        var g = Scene.leaves(a)
        var up = a.parent
        while let i = up, groups[i].clock == nil {
            g = min(g, Scene.leaves(groups[i]))
            up = groups[i].parent
        }
        return g
    }

    /// When `a` has left on the first pass of every clock above it, in scene time: `Scene.gone` with `firstPass` in
    /// place of `forGood`. Infinite for a thing that never leaves; nil where a clock it leaves under is a formula or
    /// stands still.
    func firstLeave(_ a: Actor) -> Double? {
        var g = Scene.leaves(a)
        var up = a.parent, steps = 0
        while let i = up, steps <= groups.count {
            if let c = groups[i].clock, g.isFinite {
                guard let outer = c.firstPass(g) else { return nil }
                g = outer
            }
            g = min(g, Scene.leaves(groups[i]))
            up = groups[i].parent
            steps += 1
        }
        return g
    }

    /// The clocked groups above `target` and those at or above the group `reader`, innermost first, with the ones
    /// both share dropped: a time crosses only the clocks the two do not stand under together.
    private func unsharedClocks(of target: Actor, inParent reader: Int?) -> (up: [Int], down: [Int]) {
        func chain(_ from: Int?) -> [Int] {
            var out: [Int] = [], up = from, steps = 0
            while let i = up, steps <= groups.count {
                if groups[i].clock != nil { out.append(i) }
                up = groups[i].parent
                steps += 1
            }
            return out
        }
        let t = chain(target.parent), r = chain(reader)
        let shared = Set(t).intersection(r)
        return (t.filter { !shared.contains($0) }, r.filter { !shared.contains($0) })
    }

    /// Time `x` on the clock `target`'s acts run on, given on the clock a formula of a thing in the group `reader`
    /// runs on: up by first pass through the clocks above the target alone, then down through the reader's alone,
    /// outermost first. With no clock on either side, `x` itself; nil where an upward clock is a formula or stands
    /// still.
    func readerTime(_ x: Double, of target: Actor, inParent reader: Int?) -> Double? {
        guard target.underClock || reader.map({ groups[$0].underClock || groups[$0].clock != nil }) == true else { return x }
        let (up, down) = unsharedClocks(of: target, inParent: reader)
        var v = x
        for i in up {
            guard let outer = groups[i].clock!.firstPass(v) else { return nil }
            v = outer
        }
        for i in down.reversed() { v = groups[i].clock!.time(v) }
        return v
    }

    /// Why `readerTime` gives nil for `target` read from the group `reader`: the words of the first upward clock that
    /// does not map back.
    func readerTimeRefusal(of target: Actor, inParent reader: Int?) -> String {
        let (up, _) = unsharedClocks(of: target, inParent: reader)
        for i in up { if let why = groups[i].clock!.unmappable { return why } }
        return "runs on a clock whose times do not map back to the movie's"
    }

    /// Each formula clock worked out at every frame time of the scene, strictly: drawing never throws, so one that
    /// fails at some moment, or gives a point, is refused when the scene is read, with that moment named.
    func checkClockFormulas() throws {
        let clocked = groups.indices.filter { groups[$0].clock?.formula != nil }
        guard !clocked.isEmpty else { return }
        let fps = env.fps
        let count = Int((until * fps).rounded(.up)) + 1
        for k in 0..<count {
            let at = Double(k) / fps
            for i in clocked {
                let c = groups[i].clock!, f = c.formula!
                let when = "at t = \(String(format: "%.2f", at)) s"
                let v: Bingo.Value
                do {
                    v = try f.evaluate(t: ownTime(groups[i], at), pose: nil, read: { _ in throw LivenError("a clock reads no thing") }, strict: true)
                } catch let failure as Bingo.Failure {
                    throw LivenError("`\(c.path).clock` is `\(f.text)`: \(failure) \(when)")
                } catch {
                    throw LivenError("`\(c.path).clock` is `\(f.text)`: \(error) \(when)")
                }
                guard case .number(let d) = v, d.isFinite else {
                    throw LivenError("`\(c.path).clock` is `\(f.text)`: it gives \(v), not a number of seconds, \(when)")
                }
            }
        }
    }
}
