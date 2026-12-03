// What a drag on a bar writes. A drag on a bar's body moves the act in time, in the terms its time is written in: a
// number stays a number; a beat, or a beat and an offset, keeps the beat and changes the offset; a `tuck` with no `at`
// is timed to `snap` and gains `at = "snap+…"`. A drag never ties a bar to a beat or unties it. A drag on one of a
// bar's keyframe dots writes that time and leaves the act's other times where they were. Its end writes the key that
// sets its length: a fly's `flight` from its take-off, an appear's `dur` as the span over 1.2, a move's, tuck's or
// exit's `dur`, a type's `dur` or `cps`, whichever the file has. Its start moves the act's time as a body drag does and
// writes that length anew, so the end stays; a fly's `land` moves and its `flight` keeps the take-off. A blink's first
// change is its `at`, the end of each dark its `off` and the start of each later dark its `on`, each the one value that
// puts that change there. Every value is written to two places, a length never under 0.01, in the act's own table,
// under the inspector's names for the same keys ("Move At", "Fly Flight"). A named move's bar is its use's: its body
// and its start write the use's `at` (a use with none is timed as the engine reads it, from 0, or from `snap` for a
// `leave`), and its end the use's `dur`, as its own or the move's scaled by the bar's new span over its old, so the
// timeline need not know how the move turns its `dur` into a bar. A use written as a name becomes a table first.
//
// Under a clock, a thing's acts are written in its own time, so a drag of `delta` scene seconds writes `delta · rate`
// of them, `rate` its row's, and a dot dragged to a scene time writes the time it is on the thing's own clock. A row
// under a clock given by a formula has no rate, and its bars do not drag. The handle at a clock's `start` drags the
// start in the terms it is written in, a beat keeping its beat.

import Foundation
import LivenKit

/// A time as the scene file writes it, read as the engine reads it and written back the other way round.
public enum TimelineTime: Equatable {
    /// Seconds, written as a number.
    case seconds(Double)
    /// A beat's name and an offset from it, written `"telnet+1.6"`, or the bare name where the offset is 0.
    case beat(String, offset: Double)

    /// What a time key holds: a number, or a name split at the first `+` or `-` after its first character. Nil for
    /// anything else, or nothing.
    public init?(_ value: Any?) {
        if let i = value as? Int { self = .seconds(Double(i)); return }
        if let d = value as? Double { self = .seconds(d); return }
        guard let s = value as? String else { return nil }
        var name = s, offset = 0.0
        if let cut = s.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }) {
            name = String(s[..<cut]).trimmingCharacters(in: .whitespaces)
            guard let o = Double(s[cut...].replacingOccurrences(of: " ", with: "")) else { return nil }
            offset = o
        }
        self = .beat(name, offset: offset)
    }

    /// The time `delta` seconds later, in the same terms.
    public func moved(by delta: Double) -> TimelineTime {
        switch self {
        case .seconds(let s): return .seconds(s + delta)
        case .beat(let name, let offset): return .beat(name, offset: offset + delta)
        }
    }

    /// What the file is given: a number to two places; a beat's name with its offset to two places, signed, and the
    /// bare name for an offset that comes to nothing.
    public var written: Any {
        switch self {
        case .seconds(let s): return Placing.hundredths(s)
        case .beat(let name, let offset):
            let o = (offset * 100).rounded() / 100
            if o == 0 { return name }
            return name + (o > 0 ? "+" : "-") + "\(Placing.hundredths(abs(o)))"
        }
    }
}

public enum TimelineDragging {
    /// What part of a bar is dragged.
    public enum Handle: Equatable {
        /// The whole bar, along the time.
        case body
        /// One of its keyframes, which writes that time.
        case dot(TimelineDot)
    }

    /// The act a part names, in the file, as the inspector's Acts pane has it; or why it does not drag.
    static func row(_ part: TimelinePart, in file: SceneFile) -> Result<(Acting.Row, SceneFile.Address), Placing.Refusal> {
        if case .go(let k) = part { return .failure(Goes.refusal(k, in: file)) }
        guard case .act(let thing, _, _) = part, let row = part.actsRow(in: file) else {
            return .failure(Placing.Refusal(message: "This act is not written in the movie file"))
        }
        if let template = row.template {
            return .failure(Placing.Refusal(message: "The `\(row.act)` is from template `\(template)`: change it there, in the text"))
        }
        if Hiding.locked(thing, in: file) {
            return .failure(Placing.Refusal(message: "`\(thing)` is locked: unlock it in the Score to change it"))
        }
        return .success((row, thing))
    }

    /// A key of the act as the engine reads it: the thing's own, else its template's, which the engine merges under
    /// the thing's table where both write the act as a table. A list of moves is the thing's alone, since a list
    /// replaces the template's.
    static func given(_ key: String, of row: Acting.Row, thing: SceneFile.Address, in file: SceneFile) -> Any? {
        if let own = file.value(at: row.address + key) { return own }
        guard row.index == nil, !Acting.isGroup(thing, in: file), let like = file.value(at: thing + "like") as? String else { return nil }
        let act = SceneFile.Address([.key("template"), .key(like), .key(row.act)])
        guard file.value(at: act) is [String: Any] else { return nil }
        return file.value(at: act + key)
    }

    private static func label(_ key: String, of act: String) -> String {
        Acting.keys(of: act).first { $0.name == key }?.label ?? (key == "dur" ? "Duration" : Acting.title(key))
    }

    /// Why a drag may not write the act's `keys`: one is a formula, or a param holds it, and a dragged number would
    /// put a plain value in its place. Nil when every one is free.
    static func held(_ keys: [String], of row: Acting.Row) -> (SceneFile) -> Placing.Refusal? {
        { file in
            for key in keys {
                do { try Placing.free(row.address + key, file) } catch let r as Placing.Refusal { return r } catch { return Placing.Refusal(message: "\(error)") }
            }
            return nil
        }
    }

    /// A drag of the bar's body by `delta` seconds: the act's time key moved in the terms it is written in, named as
    /// the inspector names that key ("Move At", "Fly Land"). The act is kept from starting before 0.
    /// Under a clock, `delta` is the scene's seconds, written as `delta · rate` of the thing's own, and the act is
    /// kept from starting before its own 0; `map` is its row's line from the scene's time to its own.
    public static func move(_ part: TimelinePart, bar: TimelineBar, by delta: Double, in file: SceneFile,
                            rate: Double? = 1, map: SceneSchedule.TimeMap? = nil) -> Result<Edit, Placing.Refusal> {
        if case .clock(let thing) = part { return moveClock(of: thing, by: delta, in: file, rate: rate) }
        guard let rate else { return .failure(underFormula(part)) }
        // The bar starts where the simulation does, so it is kept from going before 0 however `from` is written.
        if case .simulation(let thing) = part { return moveSimulation(of: thing, by: max(delta, -bar.start), in: file, rate: rate) }
        switch row(part, in: file) {
        case .failure(let refusal): return .failure(refusal)
        case .success(let (row, thing)):
            let key = Acting.timeKey(row.act)
            let own = map.map { local(bar, $0) } ?? bar
            // Where the act's time stands: a fly's `land` is its end; every other act's `at` is at or before its start.
            let least = -(row.act == "fly" && row.move == nil ? own.end : own.start)
            let d = max(delta * rate, least)
            if let refusal = held([key], of: row)(file) { return .failure(refusal) }
            return .success(Edit("\(Acting.title(row.act)) \(label(key, of: row.act))", needs: [thing]) { file in
                try moveTime(of: row, thing: thing, by: d, in: &file)
            })
        }
    }

    /// A drag of a simulation's bar, or of its start, by `delta` seconds: the thing's `physics.from` moved in the terms
    /// it is written in, one that is not written counting as 0, and kept from going below 0. A drag of the bar's body
    /// moves its `until` with it, where it has one; a drag of its start leaves `until` where it is.
    /// Under a clock, `from` is the thing's own time, so it moves by `delta · rate`.
    public static func moveSimulation(of thing: SceneFile.Address, by delta: Double, in file: SceneFile, rate: Double? = 1, body: Bool = true) -> Result<Edit, Placing.Refusal> {
        guard let rate else { return .failure(underFormula(thing)) }
        let physics = thing + "physics", at = physics + "from"
        guard file.value(at: physics) is [String: Any] else {
            return .failure(Placing.Refusal(message: "`\(thing)`'s `physics` is not written as a table: change it in the text"))
        }
        if Hiding.locked(thing, in: file) {
            return .failure(Placing.Refusal(message: "`\(thing)` is locked: unlock it in the Score to change it"))
        }
        do { try Placing.free(at, file) } catch let r as Placing.Refusal { return .failure(r) } catch { return .failure(Placing.Refusal(message: "\(error)")) }
        let said = file.value(at: at) ?? 0
        guard let time = TimelineTime(said) else {
            return .failure(Placing.Refusal(message: "The `physics`'s `from` is not a time to move"))
        }
        var d = delta * rate
        if case .seconds(let s) = time { d = max(d, -s) }
        let end = physics + "until"
        var until: TimelineTime? = nil
        if body, let said = file.value(at: end) {
            do { try Placing.free(end, file) } catch let r as Placing.Refusal { return .failure(r) } catch { return .failure(Placing.Refusal(message: "\(error)")) }
            guard let u = TimelineTime(said) else { return .failure(Placing.Refusal(message: "The `physics`'s `until` is not a time to move")) }
            until = u
        }
        return .success(Edit(until == nil ? "Physics From" : "Physics", needs: [thing]) { file in
            try file.set(time.moved(by: d).written, at: at)
            if let until { try file.set(until.moved(by: d).written, at: end) }
        })
    }

    /// A drag of a simulation's end to `time`, the scene's: its `physics.until` moved in the terms it is written in, a
    /// beat keeping its beat, and held at least a hundredth of a second after the bar's start, its `from`. Refused for a
    /// thing with no `until`, which is simulated to its end, and for an `until` a param or a formula holds.
    /// Under a clock, `until` is the thing's own time, so it moves by `delta · rate`.
    public static func moveUntil(of thing: SceneFile.Address, bar: TimelineBar, to time: Double, in file: SceneFile, rate: Double? = 1) -> Result<Edit, Placing.Refusal> {
        guard let rate else { return .failure(underFormula(thing)) }
        let physics = thing + "physics", at = physics + "until"
        guard file.value(at: physics) is [String: Any], let said = file.value(at: at) else {
            return .failure(Placing.Refusal(message: "A simulation runs to its thing's end"))
        }
        if Hiding.locked(thing, in: file) {
            return .failure(Placing.Refusal(message: "`\(thing)` is locked: unlock it in the Score to change it"))
        }
        do { try Placing.free(at, file) } catch let r as Placing.Refusal { return .failure(r) } catch { return .failure(Placing.Refusal(message: "\(error)")) }
        guard let until = TimelineTime(said) else {
            return .failure(Placing.Refusal(message: "The `physics`'s `until` is not a time to move"))
        }
        let d = (max(time, bar.start + 0.01) - bar.end) * rate
        return .success(Edit("Physics Until", needs: [thing]) { file in
            try file.set(until.moved(by: d).written, at: at)
        })
    }

    /// A drag of a clock's handle by `delta` seconds: its `start` moved in the terms it is written in, a beat keeping
    /// its beat, one that is not written counting as 0, seconds kept from going below 0. A `start` is the time of the
    /// group the clock is on, so under a clock above it the drag is `delta · rate` of that one's. Refused for a clock
    /// given by a formula, a locked thing, or a `start` a param or a formula holds.
    public static func moveClock(of thing: SceneFile.Address, by delta: Double, in file: SceneFile, rate: Double? = 1) -> Result<Edit, Placing.Refusal> {
        guard let rate else { return .failure(underFormula(thing)) }
        let clock = thing + "clock", at = clock + "start"
        let written = file.value(at: clock)
        if written is String {
            return .failure(Placing.Refusal(message: "`\(thing)`'s clock is given by a formula: change it in the text"))
        }
        guard written == nil || written is [String: Any] else {
            return .failure(Placing.Refusal(message: "`\(thing)`'s `clock` is not a table: change it in the text"))
        }
        if Hiding.locked(thing, in: file) {
            return .failure(Placing.Refusal(message: "`\(thing)` is locked: unlock it in the Score to change it"))
        }
        do { try Placing.free(at, file) } catch let r as Placing.Refusal { return .failure(r) } catch { return .failure(Placing.Refusal(message: "\(error)")) }
        guard let time = TimelineTime(file.value(at: at) ?? 0) else {
            return .failure(Placing.Refusal(message: "The clock's `start` is not a time to move"))
        }
        var d = delta * rate
        if case .seconds(let s) = time { d = max(d, -s) }
        let moved = time.moved(by: d).written
        return .success(Edit("Clock Start", needs: [thing]) { file in
            if file.value(at: clock) == nil { try file.set(["start": moved], at: clock) } else { try file.set(moved, at: at) }
        })
    }

    /// Why a thing under a clock given by a formula does not drag.
    static func underFormula(_ thing: SceneFile.Address) -> Placing.Refusal {
        Placing.Refusal(message: "`\(thing)` runs on a clock given by a formula: change its times in the text")
    }

    static func underFormula(_ part: TimelinePart) -> Placing.Refusal {
        switch part {
        case .act(let thing, _, _), .simulation(let thing), .clock(let thing): return underFormula(thing)
        case .beat, .still, .poster, .go: return Placing.Refusal(message: "This runs on a clock given by a formula: change its times in the text")
        }
    }

    /// A bar taken from the scene's time to the thing's own by `map`, its earlier time first.
    static func local(_ bar: TimelineBar, _ map: SceneSchedule.TimeMap) -> TimelineBar {
        let a = map.local(bar.start), b = map.local(bar.end)
        var dark = bar.dark.map { SceneSchedule.Span(start: min(map.local($0.start), map.local($0.end)), end: max(map.local($0.start), map.local($0.end))) }
        if map.rate < 0 { dark.reverse() }
        return TimelineBar(act: bar.act, move: bar.move, entry: bar.entry, label: bar.label, kind: bar.kind, start: min(a, b), end: max(a, b),
                           dark: dark, template: bar.template, named: bar.named, state: bar.state)
    }

    /// The act's time key moved by `delta` seconds in the terms it is written in.
    private static func moveTime(of row: Acting.Row, thing: SceneFile.Address, by delta: Double, in file: inout SceneFile) throws {
        let key = Acting.timeKey(row.act)
        // A tuck with no `at` is timed to `snap`, as is a `leave`; an `enter` or an accent's move with none, from 0.
        let unsaid: Any? = row.act == "tuck" || row.act == "leave" ? "snap" : row.move != nil ? 0 : nil
        let said = given(key, of: row, thing: thing, in: file) ?? unsaid
        guard let time = TimelineTime(said) else {
            throw Placing.Refusal(message: "The `\(row.act)`'s `\(key)` is not a time to move")
        }
        try Acting.tabled(row, in: &file)
        try file.set(time.moved(by: delta).written, at: row.address + key)
    }

    /// The key that makes the act's bar `span` seconds long, and what it is given: a fly's `flight`, an appear's `dur`
    /// as the span over 1.2, a move's, tuck's or exit's `dur`, a type's `dur` or `cps`, whichever the file has.
    private static func length(of row: Acting.Row, thing: SceneFile.Address, bar: TimelineBar, span: Double,
                               in file: SceneFile, catalog: MotionCatalog) -> Result<(key: String, value: (SceneFile) throws -> Any), Placing.Refusal> {
        func written(_ x: Double) -> Any { Placing.hundredths(max(x, 0.01)) }
        if let name = row.move {
            // The use's `dur`, its own or its move's, scaled as the bar is.
            let was = bar.end - bar.start
            guard was > 0 else { return .failure(Placing.Refusal(message: "The move `\(name)` has no length to drag")) }
            return .success(("dur", { file in
                guard let dur = try number(given("dur", of: row, thing: thing, in: file)) ?? catalog.move(named: name)?.dur else {
                    throw Placing.Refusal(message: "There is no move `\(name)`")
                }
                return written(dur * max(span, 0.01) / was)
            }))
        }
        switch row.act {
        case "fly": return .success(("flight", { _ in written(span) }))
        case "appear": return .success(("dur", { _ in written(span / 1.2) }))
        case "move", "accent", "tuck", "exit": return .success(("dur", { _ in written(span) }))
        case "type":
            let was = bar.end - bar.start, wanted = max(span, 0.01)
            guard was > 0 else { return .failure(Placing.Refusal(message: "A line of one character has no length to drag")) }
            let key = given("dur", of: row, thing: thing, in: file) != nil ? "dur" : "cps"
            return .success((key, { file in
                if key == "dur" {
                    guard let dur = number(given("dur", of: row, thing: thing, in: file)) else {
                        throw Placing.Refusal(message: "The `type`'s `dur` is not a number")
                    }
                    return written(dur * wanted / was)
                }
                let cps = number(given("cps", of: row, thing: thing, in: file)) ?? 20
                return Placing.hundredths(cps * was / wanted)
            }))
        default:
            return .failure(Placing.Refusal(message: "A blink's length is its On, Off and Count, in the Property Inspector"))
        }
    }

    /// A drag of one of the bar's keyframe dots to `time`: that time written, the act's others kept, named as the
    /// inspector names the key that moves ("Move Duration", "Fly Flight", "Move At", "Blink Off"). `catalog` gives a
    /// named move's own `dur` where its use says none; the built-ins where none is given.
    /// Under a clock, `time` is the scene's, written as the time it is on the thing's own clock through `map`.
    public static func drag(_ part: TimelinePart, bar sceneBar: TimelineBar, dot sceneDot: TimelineDot, to sceneTime: Double, in file: SceneFile,
                            catalog: MotionCatalog? = nil, rate: Double? = 1, map: SceneSchedule.TimeMap? = nil) -> Result<Edit, Placing.Refusal> {
        if case .clock(let thing) = part { return moveClock(of: thing, by: sceneTime - sceneDot.time, in: file, rate: rate) }
        guard let rate else { return .failure(underFormula(part)) }
        if case .simulation(let thing) = part {
            if sceneDot.pose == .end { return moveUntil(of: thing, bar: sceneBar, to: sceneTime, in: file, rate: rate) }
            guard sceneDot.pose == .start else { return .failure(Placing.Refusal(message: "A simulation runs to its thing's end")) }
            // Its start is held before its end where it has an `until`, as its end is held after its start.
            var to = max(sceneTime, 0)
            if file.value(at: thing + "physics" + "until") != nil { to = min(to, sceneBar.end - 0.01) }
            return moveSimulation(of: thing, by: to - sceneBar.start, in: file, rate: rate, body: false)
        }
        if let map, map.rate < 0 {
            return .failure(Placing.Refusal(message: "This act runs backward on its clock: drag its bar, or change its times in the Property Inspector"))
        }
        let bar = map.map { local(sceneBar, $0) } ?? sceneBar
        let time = map.map { $0.local(sceneTime) } ?? sceneTime
        let dot = map.map { TimelineDot(sceneDot.pose, at: $0.local(sceneDot.time)) } ?? sceneDot
        switch row(part, in: file) {
        case .failure(let refusal): return .failure(refusal)
        case .success(let (row, thing)):
            func named(_ key: String) -> String { "\(Acting.title(row.act)) \(label(key, of: row.act))" }
            if let move = row.move {
                switch dot.pose {
                case .start, .end: break
                case .change:
                    return .failure(Placing.Refusal(message: "This act is the move `\(move)`: drag its bar, or change it in the Property Inspector"))
                }
            }
            if row.act == "blink" {
                guard case .change(let n) = dot.pose else {
                    return .failure(Placing.Refusal(message: "A blink's dots are its changes of dark and lit"))
                }
                return blink(row, thing: thing, bar: bar, change: n, to: time, named: named)
                    .flatMap { edit in
                        let key = n == 0 ? "at" : n % 2 == 1 ? "off" : "on"
                        return held([key], of: row)(file).map { .failure($0) } ?? .success(edit)
                    }
            }
            let span: Double, delta: Double?
            switch (dot.pose, row.act == "fly" && row.move == nil) {
            case (.start, true):
                // A fly's take-off: its `flight`, from `land`.
                (span, delta) = (bar.end - min(time, bar.end - 0.01), nil)
            case (.end, false):
                (span, delta) = (max(time, bar.start + 0.01) - bar.start, nil)
            case (.end, true):
                // A fly's `land` moves and its `flight` keeps the take-off where it was.
                let t = max(time, bar.start + 0.01)
                (span, delta) = (t - bar.start, t - bar.end)
            case (.start, false):
                // The act's time moves and its length is written anew, so its end stays; never before 0.
                let t = min(max(time, 0), bar.end - 0.01)
                (span, delta) = (bar.end - t, t - bar.start)
            case (.change, _):
                return .failure(Placing.Refusal(message: "Only a blink's dots are its changes"))
            }
            switch length(of: row, thing: thing, bar: bar, span: span, in: file, catalog: catalog ?? MotionCatalog(folders: [])) {
            case .failure(let refusal): return .failure(refusal)
            case .success(let (key, value)):
                let name = named(delta == nil ? key : Acting.timeKey(row.act))
                if let refusal = held(delta == nil ? [key] : [key, Acting.timeKey(row.act)], of: row)(file) { return .failure(refusal) }
                return .success(Edit(name, needs: [thing]) { file in
                    if let delta { try moveTime(of: row, thing: thing, by: delta, in: &file) }
                    try Acting.tabled(row, in: &file)
                    try file.set(try value(file), at: row.address + key)
                })
            }
        }
    }

    /// A blink's change `n` dragged to `time`: the first is its `at`; the end of dark `i` is `at + i × (off + on) +
    /// off`, so writes `off`; the start of dark `i` after the first is `at + i × (off + on)`, so writes `on`. Its
    /// `off` and `on` are read from its dark spells, which is what the engine made of them.
    private static func blink(_ row: Acting.Row, thing: SceneFile.Address, bar: TimelineBar, change n: Int, to time: Double,
                              named: (String) -> String) -> Result<Edit, Placing.Refusal> {
        let spells = bar.dark
        guard !spells.isEmpty, n / 2 < spells.count else {
            return .failure(Placing.Refusal(message: "The blink has no such change"))
        }
        let at = spells[0].start, i = n / 2
        if n == 0 {
            let d = max(time, 0) - at
            return .success(Edit(named("at"), needs: [thing]) { file in try moveTime(of: row, thing: thing, by: d, in: &file) })
        }
        let off = spells[0].end - spells[0].start
        if n % 2 == 1 {
            let on = spells.count > 1 ? spells[1].start - spells[0].end : 0
            let value = Placing.hundredths(max((time - at - Double(i) * on) / Double(i + 1), 0.01))
            return .success(Edit(named("off"), needs: [thing]) { file in try file.set(value, at: row.address + "off") })
        }
        let value = Placing.hundredths(max((time - at) / Double(i) - off, 0.01))
        return .success(Edit(named("on"), needs: [thing]) { file in try file.set(value, at: row.address + "on") })
    }
}

/// A number the file holds, whole or not.
private func number(_ value: Any?) -> Double? {
    if let i = value as? Int { return Double(i) }
    return value as? Double
}
