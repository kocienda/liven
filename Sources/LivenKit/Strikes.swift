import Foundation

/// The constants of `squash`, the one curve of how a thing deforms after it is struck, in one place: the speed that
/// gives a thing its material's whole `give`, the most it may give, how long it takes to ease away and how many times
/// a material of `ring` 1 crosses true as it does, as the Materials reel settled them: eased away over 0.8 s, so a
/// thing that flattens stays down long enough to be seen, and crossing true four times, so jelly's quiver is slower
/// than the frame rate and reads at 30 fps as a quiver rather than a flicker.
enum Squash {
    /// The struck speed, px a second, at which a thing gives its material's whole `give`.
    static let referenceSpeed = 1000.0
    /// The most a thing gives, as a share of its size, however hard it is struck.
    static let cap = 0.5
    /// How long, in seconds, a deformation takes to ease away.
    static let time = 0.8
    /// How many times a thing of `ring` 1 crosses true as its deformation eases away; `ring` 0 crosses none.
    static let crossings = 4.0

    /// The share a thing gives `since` seconds after it was struck at `speed`, made of `give` and `ring`: positive
    /// flattened, negative stretched, 0 once it has eased away. Its size is `give` times the speed over
    /// `referenceSpeed`, held to `cap`; it falls off as the square of the time left, and crosses true about `ring`
    /// times `crossings` times as it does.
    static func share(give: Double, ring: Double, speed: Double, since: Double) -> Double {
        guard give > 0, speed > 0, since >= 0, since < time else { return 0 }
        let size = min(give * speed / referenceSpeed, cap)
        let u = since / time
        let left = (1 - u) * (1 - u)
        return size * left * cos(Double.pi * ring * crossings * u)
    }
}

/// The constants of `stretch`, the law of stretch as a curve, in one place: the speed at which a thing lengthens by
/// its material's whole `give`, the most it may lengthen, and the short step a thing that is not simulated is read
/// over for its speed, fixed so the speed does not change with the movie's rate.
enum Stretch {
    /// The speed, px a second, at which a thing lengthens by its material's whole `give`.
    static let referenceSpeed = 2000.0
    /// The most a thing lengthens, as a share of its size, however fast it goes.
    static let cap = 0.3
    /// The step, in seconds, between the two places a thing's speed is read from.
    static let step = 1.0 / 120

    /// The share a thing of `give` lengthens by at `speed`: `give` times the speed over `referenceSpeed`, held to
    /// `cap`, and 0 for a thing that does not give or does not move.
    static func share(give: Double, speed: Double) -> Double {
        guard give > 0, speed > 0, speed.isFinite else { return 0 }
        return min(give * speed / referenceSpeed, cap)
    }
}

/// The constants of `carry`, follow through as a reader, in one place: how a thing's soft body carries on past its
/// motion and swings back across true as `squash` does after a strike. Each change of its speed is answered by the
/// squash curve's shape over `Squash.time`, so a thing stopped at once from `v` carries on by its material's `give`
/// times `v` over `Stretch.referenceSpeed` of its size and crosses true about `ring` times `Squash.crossings` times,
/// and one that starts from rest drags back the same; at a steady speed it is true.
enum Carry {
    /// The step, in seconds, between the velocities the sum reads.
    static let step = 1.0 / 60
    /// How many changes of speed the sum reads, so that `samples · step` is `Squash.time`.
    static let samples = 48

    /// A time a reader reads a thing's motion at, laid on a grid of a nanosecond. A part's `carry` reads its speed
    /// at 49 moments, each of which poses the parts above it, whose own `carry` reads 49 more: `t − k·step − j·step`
    /// and `t − (k + j)·step` are one moment but not one `Double`, and a pass keeps each pose by its time's exact
    /// bits (`PoseMemo`), so without the grid nothing is found again and a rig three parts deep works out 49³ poses
    /// a frame. On the grid, every path names a moment by the same bits.
    static func onGrid(_ u: Double) -> Double { (u * 1e9).rounded() / 1e9 }

    /// Where a thing of `give` and `ring` carries on to, a share of its size along each axis, from `velocities`, its
    /// velocity now and then each `step` before, `samples + 1` of them, newest first: the sum of each change of speed
    /// against the way it changed, weighed by how long ago it came and the squash curve's ring, each axis held to
    /// `Stretch.cap`. Zero for a thing that does not give.
    static func share(give: Double, ring: Double, velocities v: [(x: Double, y: Double)]) -> (x: Double, y: Double) {
        guard give > 0, v.count >= 2 else { return (0, 0) }
        var sx = 0.0, sy = 0.0
        for k in 0..<(v.count - 1) {
            let u = Double(k) * step / Squash.time
            guard u < 1 else { break }
            let c = (1 - u) * (1 - u) * cos(Double.pi * ring * Squash.crossings * u)
            sx += c * (v[k].x - v[k + 1].x)
            sy += c * (v[k].y - v[k + 1].y)
        }
        let g = -give / Stretch.referenceSpeed
        func held(_ s: Double) -> Double { s.isFinite ? min(max(g * s, -Stretch.cap), Stretch.cap) : 0 }
        return (held(sx), held(sy))
    }
}

/// The constants of a go's `settle`, how a part ends its trip as what it is made of, in one place: the most it passes
/// its mark by, the share of the go's time the settle takes, the pass at which it takes all of that, and how early the
/// pass begins. A part passes by its `jaunt` times its material's `give` of the trip and swings back across true
/// about `ring` times `Squash.crossings` times, as `squash` ends.
enum Settle {
    /// The most a part passes its mark by, as a share of its trip.
    static let cap = 0.3
    /// The share of the go's time the settle takes, at a pass of `fullPass` or more.
    static let time = 0.4
    /// The pass at which the settle takes its whole `time`; a smaller pass takes less in step.
    static let fullPass = 0.1
    /// How long before the go's `ease` lands the pass begins, as a share of the settle's time.
    static let lead = 0.5

    /// The curve a part made of `give` and `ring` moves by at `jaunt` under a go whose `ease` is `base`: nil where
    /// it passes nothing, a part that does not give or a `jaunt` of 0, which moves by the go's `ease` exactly.
    static func curve(base: Curve, give: Double, ring: Double, jaunt: Double) -> Curve? {
        let pass = min(jaunt * give, cap)
        guard pass > 0, pass.isFinite else { return nil }
        return .settled(base: base, pass: pass, swings: 1 + max(0, ring) * Squash.crossings)
    }

    /// The swing at `w`, the settle's time as a fraction: out past true and back `swings` half turns, falling off as
    /// the square of the time left, 0 at both ends.
    static func swing(_ w: Double, swings n: Double) -> Double {
        guard w > 0, w < 1 else { return 0 }
        return (1 - w) * (1 - w) * sin(Double.pi * n * w)
    }

    /// The swing's first and greatest height, which the curve divides by so the swing itself is as high as the part's
    /// pass: where the swing's slope is 0 inside its first quarter turn, found by bisection.
    static func peak(swings n: Double) -> Double {
        let k = Double.pi * max(n, 1)
        var lo = 0.0, hi = 0.5 / max(n, 1)
        for _ in 0..<40 {
            let w = (lo + hi) / 2
            if (1 - w) * k * cos(k * w) - 2 * sin(k * w) > 0 { lo = w } else { hi = w }
        }
        return swing((lo + hi) / 2, swings: max(n, 1))
    }
}

/// A strike an act gives the thing it carries: `when`, in the thing's own time, and the speed the act's curve lost
/// there at once, px a second along the way it was traveling, in the space the thing is written in.
struct ActStrike: Equatable {
    var when: Double
    var vx: Double, vy: Double
}

extension Scene {
    /// Every strike each thing's acts give it, worked out once when the movie is read from each act's curve, distance
    /// and time, nothing sampled: wherever the curve's speed breaks (`Curve.strikes`), the thing is struck by that
    /// share of its trip's speed along the line it was traveling. A `fly` and a `move` strike: a move that goes `to`
    /// a place along its straight line, a thrown one (`arc`) along its parabola, and one `along` written path data
    /// along the path. A move that ends `gone` does not strike at its end, an `exit` and a `tuck` end with the thing
    /// gone and strike nothing, and a move along another shape's outline goes where that shape leads, so it and the
    /// moves after it strike nothing. A simulated thing's acts strike only before the simulation takes it (`from`).
    /// Things with no strike have no entry.
    func workActStrikes() -> [Target: [ActStrike]] {
        var out: [Target: [ActStrike]] = [:]
        // Only a `fly` and a move strike: each thing is asked through its array, and copied only where it has one.
        for j in 0 ..< groups.count + actors.count {
            let x: Target = j < groups.count ? .group(j) : .shape(j - groups.count)
            let strikes: Bool
            switch x {
            case .shape(let n): strikes = !actors[n].moves.isEmpty || actors[n].enter.isFly
            case .group(let i): strikes = !groups[i].moves.isEmpty || groups[i].enter.isFly
            }
            guard strikes else { continue }
            let a = actor(x)
            var found: [ActStrike] = []
            func add(_ when: Double, _ vx: Double, _ vy: Double) {
                guard when.isFinite, vx.isFinite, vy.isFinite, vx != 0 || vy != 0 else { return }
                found.append(ActStrike(when: when, vx: vx, vy: vy))
            }
            if case .fly(let e) = a.enter, e.flight > 0 {
                let curve = e.ease ?? .power(.cubic, .out)
                for s in curve.strikes {
                    // An arced flight is lifted `arc · 4u(1 − u)` at `u` of its way, so it comes down as it lands.
                    let u = curve.value(s.at)
                    add(e.land - e.flight + s.at * e.flight, (a.x - e.fromX) * s.speed / e.flight, (a.y - e.fromY - 4 * e.arc * (1 - 2 * u)) * s.speed / e.flight)
                }
            }
            var rest = (x: a.x, y: a.y)
            moves: for m in a.moves {
                let leave = m.at + a.index * m.stagger
                var after = rest
                if let to = m.to { after = (to[0], to[1]) }
                // The curve `posed` moves it on: a thrown trip with no `ease` runs steady, every other in and out.
                let curve = m.ease ?? (m.arc != 0 && m.along == nil ? .linear : .power(.cubic, .inOut))
                let strikes = m.dur > 0 ? curve.strikes.filter { !(m.gone && $0.at >= 1) } : []
                switch m.along {
                case .shape?:
                    break moves
                case .data(let measure)?:
                    let end = measure.locate(measure.length).point
                    after = (rest.x + Double(end.x), rest.y + Double(end.y))
                    for s in strikes {
                        let angle = measure.locate(curve.value(s.at) * measure.length).angle
                        let speed = measure.length * s.speed / m.dur
                        add(leave + s.at * m.dur, speed * cos(angle), speed * sin(angle))
                    }
                case nil:
                    for s in strikes {
                        // A thrown trip is lifted `arc · 4v(1 − v)` at `v` of its way, so it comes down as it lands.
                        let v = curve.value(s.at)
                        add(leave + s.at * m.dur, (after.x - rest.x) * s.speed / m.dur, (after.y - rest.y - 4 * m.arc * (1 - 2 * v)) * s.speed / m.dur)
                    }
                }
                rest = after
            }
            if a.simulation != nil, let from = a.physics?.from { found.removeAll { $0.when >= from } }
            guard !found.isEmpty else { continue }
            out[x] = found.sorted { $0.when < $1.when }
        }
        return out
    }

    /// `impact` or `squash` of `x` at `t`: its latest strike at or before `t`, of those the bake recorded on it as a
    /// simulated thing (`impacts`) and those its acts give it (`actStrikes`), the later winning. `impact` gives
    /// `[when, speed, line]`, `line` the way it was traveling into the strike as a point of length 1 in the frame, and
    /// `when` the movie's end plus one second before the first, as `hit` gives, with no speed and no line; `squash`
    /// the share its material gives then (`Squash.share`), 0 for a thing with no material, one whose material does
    /// not give and one never struck. An act's strike is found on the thing's own time, its `when` given on the clock
    /// the reader in the group `parent` runs on, as `land` is, and its speed and line taken into the frame through the
    /// group the thing is written in.
    func strikeValue(_ what: String, _ x: Target, at t: Double, impacts: [[Impact]]?, parent: Int?) -> Bingo.Value {
        strikeValue(what, x, actorAt(x), at: t, impacts: impacts, parent: parent)
    }

    /// `strikeValue` for the actor at `ap`, `x`'s, read where it stands.
    private func strikeValue(_ what: String, _ x: Target, _ ap: UnsafePointer<Actor>, at t: Double, impacts: [[Impact]]?, parent: Int?) -> Bingo.Value {
        let rate = Double(physics.rate)
        var latest: (when: Double, at: Double, speed: Double, lx: Double, ly: Double, since: Double)?
        if let i = ap.pointee.simulation, let all = impacts, all.indices.contains(i),
           let hit = all[i].last(where: { Double($0.step) / rate <= t + 1e-9 }) {
            let when = Double(hit.step) / rate
            latest = (when, when, hit.speed, hit.lx, hit.ly, t - Double(hit.step) / rate)
        }
        if let own = actStrikes[x] {
            let lt = ownTime(ap, t)
            if let hit = own.last(where: { $0.when <= lt + 1e-9 }) {
                let at = ap.pointee.underClock ? sceneMoment(ap.pointee, local: hit.when, t: t, lt: lt) : hit.when
                if latest.map({ at > $0.at }) ?? true {
                    var vx = hit.vx, vy = hit.vy
                    if let g = ap.pointee.parent {
                        let m = (framePose(groupAt(g), t)?.0 ?? restFrame(groupAt(g).pointee)).frameMatrix(group: true)
                        (vx, vy) = (Double(m.a) * vx + Double(m.c) * vy, Double(m.b) * vx + Double(m.d) * vy)
                    }
                    let speed = (vx * vx + vy * vy).squareRoot()
                    if speed > 0 {
                        latest = (readerTime(hit.when, of: ap.pointee, inParent: parent) ?? at, at, speed, vx / speed, vy / speed, lt - hit.when)
                    }
                }
            }
        }
        if what == "impact" {
            guard let latest else { return .list([.number(until + 1), .number(0), .point(0, 0)]) }
            return .list([.number(latest.when), .number(latest.speed), .point(latest.lx, latest.ly)])
        }
        guard let latest, let m = materialNumbers(of: x) else { return .number(0) }
        return .number(Squash.share(give: m.give, ring: m.ring, speed: latest.speed, since: latest.since))
    }

    /// The stirs of what `kept`'s strike readers give, or nil where they stir the whole movie: from each strike of
    /// each thing it names until its give has eased away (`Squash.time`), each end `push` later, in the movie's time
    /// through the clocks above that thing. A simulated thing's strikes are the bake's, found at any step, and a
    /// thing under a clock that repeats, stands still or runs by a formula is struck again each pass, so either
    /// stirs the whole movie; so does a name that cannot be resolved. A reader given no name reads `own`, the thing the
    /// formula is on.
    func strikeStirs(_ kept: Bingo.Kept, push: Double, own: Target? = nil) -> [ClosedRange<Double>]? {
        guard kept.readsStrikes else { return [] }
        var eased: [ClosedRange<Double>] = []
        for r in kept.reads() where Bingo.strikeReaders.contains(r.what) {
            guard let targets = try? reached(r, for: kept, own: own) else { return nil }
            for y in targets {
                let a = actor(y)
                if a.simulation != nil { return nil }
                guard let strikes = actStrikes[y] else { continue }
                var up = a.parent, steps = 0
                while let i = up, steps <= groups.count {
                    if let c = groups[i].clock {
                        guard c.formula == nil, c.speed != 0, c.mode == .once || c.mode == .hold else { return nil }
                    }
                    up = groups[i].parent
                    steps += 1
                }
                let map = timeMap(above: a.parent)
                if map.formula { return nil }
                for s in strikes {
                    let from = map.map?.scene(s.when) ?? s.when, to = map.map?.scene(s.when + Squash.time) ?? s.when + Squash.time
                    eased.append(min(from, to)...(max(from, to) + push))
                }
            }
        }
        return eased
    }
}
