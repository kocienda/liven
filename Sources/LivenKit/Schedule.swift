import Foundation

/// When everything of a scene happens, by its address in the scene file: what an editor draws a timeline from. It
/// is read from the same actors the frames are painted from, once per scene, and changes nothing in the drawing.
///
/// `items` holds what the scene file writes: the groups first, in the order the scene keeps them (by name), and
/// then the shapes in draw order, as `SceneLayout` has them. A shape a cast member file holds is not written by the scene
/// file and has no item; its cast member's use does.
public struct SceneSchedule {
    /// The scene's length: `end` where the file says it, otherwise when the last thing has gone.
    public let length: Double
    /// The `[beats]`, earliest first.
    public let beats: [Beat]
    /// The `[stills]`, the moments kept by name, earliest first.
    public let stills: [Still]
    public let items: [Item]
    /// The `[[go]]`s, earliest first, for the ruler.
    public var goes: [Go] = []

    /// How many things a picture of the scene leaves out: each hidden thing that is not in a hidden group, which
    /// leaves it out with the group.
    public var hiddenCount: Int {
        let hidden = Set(items.filter(\.hidden).map(\.address))
        return items.filter { $0.hidden && !($0.parent.map(hidden.contains) ?? false) }.count
    }

    public struct Beat: Equatable {
        public let name: String
        public let time: Double

        public init(name: String, time: Double) {
            self.name = name
            self.time = time
        }
    }

    public struct Still: Equatable {
        public let name: String
        /// The second it names, with its beat and offset resolved.
        public let time: Double

        public init(name: String, time: Double) {
            self.name = name
            self.time = time
        }
    }

    /// A stretch of time from `start` to `end`.
    public struct Span: Equatable {
        public let start: Double, end: Double

        public init(start: Double, end: Double) {
            self.start = start
            self.end = end
        }
    }

    /// The line from the scene's time to a thing's own time on the first pass of every clock above it:
    /// `local = rate · scene + offset`. The timeline draws in scene time and writes local times through it.
    public struct TimeMap: Equatable {
        public let rate: Double, offset: Double

        public init(rate: Double, offset: Double) {
            self.rate = rate
            self.offset = offset
        }

        public func local(_ scene: Double) -> Double { rate * scene + offset }
        public func scene(_ local: Double) -> Double { (local - offset) / rate }
    }

    /// A group's `clock` as the timeline draws it.
    public struct Clock: Equatable {
        /// `once`, `loop`, `ping-pong`, `hold`, or `formula`.
        public let mode: String
        /// Where the clock starts, in the group's own time, and how fast it runs; 0 and 1 for a formula.
        public let start: Double, speed: Double
        public let span: Double?, count: Int?
        /// Each pass in scene time, the first the one the acts are drawn solid on; none for a formula or a clock
        /// that stands still, and at most 200, each starting within the scene's length.
        public let passes: [Span]
        /// Every act of everything under it, at any depth, on the first pass, in scene time.
        public let inside: [Act]
        /// Where `clock` is written: `group.<name>.clock`, or `shape[n].clock` for a cast member's use.
        public let address: SceneFile.Address
    }

    public struct Act: Equatable {
        /// The act's key in the file: `fly`, `appear`, `move`, `accent`, `draw`, `tuck`, `exit`, `blink` or `type`.
        public let name: String
        /// For a move, an accent or a draw, its place among the thing's moves, accents or draws; nil for every other act.
        public let move: Int?
        /// For a move, an accent or a draw, where the file writes it (`shape[3].move[1]`); nil otherwise.
        public let address: SceneFile.Address?
        /// When it begins and ends, as the drawing has them: a fly from its take-off to `land`; an appear from `at`
        /// to when it has grown to its size; a move, accent, tuck or exit from its start, staggered by index, for its
        /// duration; a blink from `at` to the end of its last dark, or with `stay = false` to when the last dark
        /// begins and the thing is gone; a type from `at` until its last character is there.
        public let start: Double, end: Double
        /// For a blink, each stretch it is dark, in order. With `stay = false` the last one never ends: its `end` is
        /// infinite. Empty for every other act.
        public let dark: [Span]
        /// The named move the act is from (`enter = "pop"` makes an `appear` whose `named.move` is `pop`); nil for
        /// an act the file writes out.
        public var named: Named? = nil
        /// For a move a `go` made, the go and its state; its `move` is then nil. A written move's `move` counts
        /// the thing's written moves alone.
        public var state: GoUse? = nil
    }

    /// A named move's use, as an act from it remembers it: the key it is under, its entry in an `accent` list, the
    /// move's name, and where the scene file writes the use.
    public struct Named: Equatable {
        /// `enter`, `leave` or `accent`.
        public let key: String
        /// Its place in the file's `accent` list; nil for a use written alone.
        public let index: Int?
        public let move: String
        /// `shape[3].enter`, `shape[3].accent[1]`; nil for a use a cast member file writes.
        public let address: SceneFile.Address?

        public init(key: String, index: Int?, move: String, address: SceneFile.Address?) {
            self.key = key
            self.index = index
            self.move = move
            self.address = address
        }
    }

    public struct Item {
        /// What it is, as `SceneLayout` names it.
        public let kind: SceneLayout.Item.Kind
        /// Where the scene file writes it: `shape[7]`, `group.cable`, `shape[12]` for a cast member's use.
        public let address: SceneFile.Address
        /// The group it is in, by its address.
        public let parent: SceneFile.Address?
        /// When it is first in the frame: its own arrival, or a group's it is in, whichever is later.
        public let arrives: Double
        /// When it leaves the frame for good: the earliest leaving of its own and of every group it is in;
        /// infinite for a thing that never leaves, in a scene whose `end` is written or in a still.
        public let leaves: Double
        /// Its acts, in the engine's order: how it arrives, its moves in the file's order, its tuck, its exit, its
        /// blink, its typing.
        public let acts: [Act]
        /// Whether nothing of it is drawn: it says `hide = true`, or a group it is in does. It keeps its times.
        public let hidden: Bool
        /// Whether the app leaves it alone: it says `lock = true`, or a group it is in does.
        public let locked: Bool
        /// Which copy it is of its own `each`; nil for a thing with none. Every copy has the written address.
        public var copy: SceneLayout.Copy? = nil
        /// Whether a group it is in is a copy after the first, so the file's entry for it is drawn there again.
        public var inLaterCopy = false
        /// The keys its `frame` works out in each frame, in the order `at`, `size`, `tilt`, `opacity`.
        public var framed: [String] = []
        /// When the simulation moves it: from its `physics.from` to its `until`, its leaving, or the scene's end,
        /// whichever comes first; nil for a thing that is not simulated.
        public var simulation: Span? = nil
        /// Where its `physics` table is written, which the simulation's bar edits; nil with no simulation.
        public var simulationAddress: SceneFile.Address? = nil
        /// The line from scene time to its own time, under a keyed clock; nil under no clock or a formula's.
        public var timeMap: TimeMap? = nil
        /// Whether a clock above it is a formula, so its acts are given in its own time, which maps to no one
        /// scene time.
        public var underFormula = false
        /// The clock it writes, on a clocked group's own item.
        public var clock: Clock? = nil
    }

    /// The item the scene file writes at `address`.
    public func item(at address: SceneFile.Address) -> Item? { items.first { $0.address == address } }
}

/// When everything of a pile happens: what an editor draws its timeline from. Its scene file says nothing but these
/// times and its cells, so this is the whole of what it can change there. It is read from the `Pile` the frames are
/// painted from and changes nothing in the drawing.
public struct PileSchedule: Equatable {
    /// One of the six windows, in pile order.
    public struct Window: Equatable {
        /// Its place in `lands`, from 0.
        public let index: Int
        /// When it takes off from beyond the frame: `land` less the pile's constant flight.
        public let takeOff: Double
        /// When it comes to rest: its entry of `lands`.
        public let land: Double
    }

    /// How long every window's flight in takes: a constant of the choreography, not written in the file.
    public let flight: Double
    public let windows: [Window]
    /// When the pile snaps into the slots.
    public let snap: Double
    /// When the graphics stop holding and the fade begins.
    public let until: Double
    /// How long the fade runs, as the file says or its default.
    public let fade: Double
    /// When the fade ends, which is the drawing's length.
    public var fadeEnd: Double { until + fade }

    /// The cells a pile needs, by name: the four slots, left to right, and the tray.
    public static let cells = ["slots.0", "slots.1", "slots.2", "slots.3", "tray"]
}

public extension Drawing {
    /// The times of a pile, where this drawing is one; nil for a scene of shapes and acts.
    var pileSchedule: PileSchedule? {
        guard let pile = self as? Pile else { return nil }
        return PileSchedule(flight: pile.flight,
                            windows: pile.wins.enumerated().map { PileSchedule.Window(index: $0.offset, takeOff: $0.element.land - pile.flight, land: $0.element.land) },
                            snap: pile.snap, until: pile.hold, fade: pile.fade)
    }
}

extension Scene {
    /// When every shape and group the scene file writes arrives, acts and leaves; `schedule` holds it, made on
    /// first asking.
    func makeSchedule() -> SceneSchedule {
        var items: [SceneSchedule.Item] = []
        for (i, g) in groups.enumerated() { if let item = scheduled(g, kind: g.castMember.map { .castMember(group: g.name, castMember: $0) } ?? .group(g.name), group: i) { items.append(item) } }
        for a in actors { if let item = scheduled(a, kind: .shape(a.kind)) { items.append(item) } }
        let beats = self.beats.map { SceneSchedule.Beat(name: $0.key, time: $0.value) }.sorted { ($0.time, $0.name) < ($1.time, $1.name) }
        let stills = self.stills.map { SceneSchedule.Still(name: $0.key, time: $0.value) }.sorted { ($0.time, $0.name) < ($1.time, $1.name) }
        return SceneSchedule(length: until, beats: beats, stills: stills, items: items, goes: goes)
    }

    private func scheduled(_ a: Actor, kind: SceneLayout.Item.Kind, group: Int? = nil) -> SceneSchedule.Item? {
        guard let address = a.address else { return nil }
        let (map, formula) = timeMap(above: a.parent)
        var arrives = map.map { $0.scene(Scene.arrives(a)) } ?? Scene.arrives(a)
        var up = a.parent
        while let i = up {
            let own = Scene.arrives(groups[i])
            arrives = max(arrives, timeMap(above: groups[i].parent).map.map { $0.scene(own) } ?? own)
            up = groups[i].parent
        }
        let acts = map.map { m in Scene.actList(a).map { Scene.mapped($0, m) } } ?? Scene.actList(a)
        var item = SceneSchedule.Item(kind: kind, address: address, parent: a.parent.flatMap { groups[$0].address }, arrives: arrives, leaves: Scene.gone(a, groups: groups), acts: acts,
                                   hidden: hidden(a), locked: locked(a), copy: a.copy, inLaterCopy: inLaterCopy(a), framed: Scene.frameKeys.filter { a.frame[$0]?.isEmpty == false },
                                   simulation: simulationSpan(a), simulationAddress: a.simulation == nil ? nil : SceneFile.Address(address.steps + [.key("physics")]))
        item.timeMap = map
        item.underFormula = formula
        if let c = a.clock, let group { item.clock = scheduledClock(c, of: group, at: address) }
        return item
    }

    /// The composed first-pass line of the clocks at and above the group `p`, outermost first, and whether one of
    /// them is a formula. Nil with no clock, under a formula and under a clock that stands still.
    func timeMap(above p: Int?) -> (map: SceneSchedule.TimeMap?, formula: Bool) {
        var chain: [Clock] = []
        var up = p, steps = 0
        while let i = up, steps <= groups.count {
            if let c = groups[i].clock { chain.append(c) }
            up = groups[i].parent
            steps += 1
        }
        guard !chain.isEmpty else { return (nil, false) }
        if chain.contains(where: { $0.formula != nil }) { return (nil, true) }
        var rate = 1.0, offset = 0.0
        for c in chain.reversed() {
            guard let line = c.linear else { return (nil, false) }
            rate *= line.rate
            offset = line.rate * offset + line.offset
        }
        return (SceneSchedule.TimeMap(rate: rate, offset: offset), false)
    }

    /// An act's times taken to the scene's by `m`: a clock running backward plays its end first, so start and end,
    /// and a blink's dark spans, swap.
    static func mapped(_ act: SceneSchedule.Act, _ m: SceneSchedule.TimeMap) -> SceneSchedule.Act {
        func span(_ s: Double, _ e: Double) -> (Double, Double) {
            let a = m.scene(s), b = m.scene(e)
            return m.rate < 0 ? (b, a) : (a, b)
        }
        let (s, e) = span(act.start, act.end)
        var dark = act.dark.map { d -> SceneSchedule.Span in let (a, b) = span(d.start, d.end); return SceneSchedule.Span(start: a, end: b) }
        if m.rate < 0 { dark.reverse() }
        return SceneSchedule.Act(name: act.name, move: act.move, address: act.address, start: s, end: e, dark: dark, named: act.named, state: act.state)
    }

    /// A clocked group's clock as the timeline draws it: its passes in scene time and every act under it.
    private func scheduledClock(_ c: Clock, of index: Int, at address: SceneFile.Address) -> SceneSchedule.Clock {
        let (outer, outerFormula) = timeMap(above: groups[index].parent)
        var passes: [SceneSchedule.Span] = []
        if c.formula == nil, c.speed != 0, !outerFormula, let S = c.span, S > 0 {
            let length = S / abs(c.speed)
            let n: Int
            switch c.mode {
            case .once, .hold: n = 1
            case .loop, .pingPong: n = c.count ?? 200
            }
            for k in 0..<min(n, 200) {
                var a = c.start + Double(k) * length, b = a + length
                if let outer { (a, b) = (outer.scene(a), outer.scene(b)); if a > b { swap(&a, &b) } }
                if k > 0, a >= until { break }
                passes.append(SceneSchedule.Span(start: a, end: b))
            }
        }
        var inside: [SceneSchedule.Act] = []
        func under(_ p: Int?) -> Bool {
            var up = p, steps = 0
            while let i = up, steps <= groups.count {
                if i == index { return true }
                up = groups[i].parent
                steps += 1
            }
            return false
        }
        for t in groups.filter({ under($0.parent) }) + actors.filter({ under($0.parent) }) {
            let m = timeMap(above: t.parent).map
            inside += Scene.actList(t).map { act in m.map { Scene.mapped(act, $0) } ?? act }
        }
        return SceneSchedule.Clock(mode: c.formula != nil ? "formula" : c.mode.rawValue, start: c.formula != nil ? 0 : c.start,
                                   speed: c.formula != nil ? 1 : c.speed, span: c.span, count: c.count, passes: passes, inside: inside,
                                   address: SceneFile.Address(address.steps + [.key("clock")]))
    }

    /// When a simulated thing is moved by the simulation: from its `from` to its `until`, its leaving, or the scene's
    /// end, whichever comes first.
    private func simulationSpan(_ a: Actor) -> SceneSchedule.Span? {
        guard a.simulation != nil, let p = a.physics else { return nil }
        let start = max(0, p.from)
        return SceneSchedule.Span(start: start, end: max(start, min(Scene.gone(a, groups: groups), until, p.until ?? .infinity)))
    }

    /// When an actor's own arrival first has it in the frame: a flight's take-off, the point an appearance is first
    /// drawn, or 0.
    private static func arrives(_ a: Actor) -> Double {
        switch a.enter {
        case .still: return 0
        case .fly(let e): return e.land - e.flight
        case .appear(let e): return e.at + e.dur * 0.3
        }
    }

    /// When each of an actor's acts begins and ends, in its own time and the order `actList` gives: what a clock's
    /// default span is read from, so the timeline's bars and the span agree.
    static func actSpans(_ a: Actor) -> [(start: Double, end: Double)] {
        actList(a).map { ($0.start, $0.end) }
    }

    /// An actor's acts with their times, as `pose`, `holders`, `dark` and `typed` read them.
    static func actList(_ a: Actor) -> [SceneSchedule.Act] {
        typealias Act = SceneSchedule.Act
        var acts: [Act] = []
        func named(_ use: MoveUse?) -> SceneSchedule.Named? {
            use.map { SceneSchedule.Named(key: $0.key, index: $0.index, move: $0.name, address: $0.address) }
        }
        switch a.enter {
        case .still: break
        case .fly(let e): acts.append(Act(name: "fly", move: nil, address: nil, start: e.land - e.flight, end: e.land, dark: [], named: named(e.named)))
        case .appear(let e): acts.append(Act(name: "appear", move: nil, address: nil, start: e.at, end: e.at + e.dur * 1.2, dark: [], named: named(e.named)))
        }
        var k = 0
        for m in a.moves {
            let start = m.at + a.index * m.stagger
            if let use = m.state {
                acts.append(Act(name: "move", move: nil, address: nil, start: start, end: start + m.dur, dark: [], state: use))
            } else if let use = m.named {
                acts.append(Act(name: "move", move: nil, address: nil, start: start, end: start + m.dur, dark: [], named: named(use)))
            } else {
                acts.append(Act(name: "move", move: k, address: m.address, start: start, end: start + m.dur, dark: []))
                k += 1
            }
        }
        for (k, c) in a.accents.enumerated() {
            let start = c.at + a.index * c.stagger
            acts.append(Act(name: "accent", move: k, address: c.address, start: start, end: start + c.dur, dark: [], named: named(c.named)))
        }
        for (k, d) in a.draws.enumerated() {
            let start = d.at + a.index * d.stagger
            acts.append(Act(name: "draw", move: k, address: d.address, start: start, end: start + d.dur, dark: [], named: named(d.named)))
        }
        if let k = a.tuck {
            let start = k.at + a.index * k.stagger
            acts.append(Act(name: "tuck", move: nil, address: nil, start: start, end: start + k.dur, dark: []))
        }
        if let e = a.exit { acts.append(Act(name: "exit", move: nil, address: nil, start: e.at, end: e.at + e.dur, dark: [], named: named(e.named))) }
        if let b = a.blink {
            let period = b.on + b.off
            let dark = (0..<b.count).map { i -> SceneSchedule.Span in
                let start = b.at + Double(i) * period
                return SceneSchedule.Span(start: start, end: !b.stay && i == b.count - 1 ? .infinity : start + b.off)
            }
            let last = b.at + Double(b.count - 1) * period
            acts.append(Act(name: "blink", move: nil, address: nil, start: b.at, end: b.stay ? last + b.off : last, dark: dark))
        }
        if let y = a.type, let n = a.shape?.characters {
            acts.append(Act(name: "type", move: nil, address: nil, start: y.at, end: y.at + Double(max(n - 1, 0)) / y.cps, dark: []))
        }
        return acts
    }
}
