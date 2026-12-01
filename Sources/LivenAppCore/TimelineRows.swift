import Foundation
import LivenKit

/// One row of the timeline: a shape or a group the scene file writes, with what its lanes draw.
public struct TimelineRow: Equatable {
    /// Where the scene file writes it.
    public let address: SceneFile.Address
    /// How many groups it is in: what it is indented by.
    public let depth: Int
    /// What the names' column says: the `id`, else the kind with a `text`'s or a `pill`'s words; a group's name; a
    /// cast member's use, the cast member's name.
    public let name: String
    /// The address, in caption type beside the name.
    public var caption: String { shot?.kind.rawValue ?? address.description }
    /// The name as the names' column draws it: a shot's with its number before it.
    public var shown: String { shot.map { "\($0.number) \(name)" } ?? name }
    /// Whether it is a `[group.<name>]` with something in it, which opens and closes. A cast member's use does not open: its
    /// shapes are the cast member file's.
    public let opens: Bool
    /// The group it is in.
    public let parent: SceneFile.Address?
    /// When it is first in the frame and when it leaves for good (infinite for a thing that never does).
    public var arrives: Double, leaves: Double
    /// The acts that move it, on the main lane, in the engine's order: a later one draws over an earlier.
    public let bars: [TimelineBar]
    /// What gates it, on the strip under the main lane: a blink's dark spells, a line's typing.
    public let gates: [TimelineBar]
    /// Whether it is hidden, by its own `hide` or a group's it is in: its row is grayed and nothing of it is drawn.
    public var hidden = false
    /// Whether it is locked, by its own `lock` or a group's: it cannot be selected or dragged.
    public var locked = false
    /// For one of the copies an `each` makes, which it is, from 0: such a row stands under its written row, at the
    /// same address, and draws that copy's own bars. Nil for a written row.
    public var copy: Int? = nil
    /// The keys its `frame` works out in each frame, in the order `at`, `size`, `tilt`, `opacity`: a formula has no
    /// start and no end to draw as a bar, so the row says it after the name.
    public var framed: [String] = []
    /// For a clocked group or cast member use, its clock: what runs on it, on the first pass and as ghosts on the later
    /// ones, and the handle at its `start`. Nil for a row with no clock of its own.
    public var clock: TimelineClock? = nil
    /// The line from the scene's time to the thing's own time, under a keyed clock above it; nil under none.
    public var timeMap: SceneSchedule.TimeMap? = nil
    /// How many of its own seconds one second of the scene's is: what a drag of its bars is multiplied by. 1 under
    /// no clock; nil under a clock given by a formula, whose bars do not drag.
    public var rate: Double? = 1
    /// For a breakdown's shot, its number and kind: such a row stands for the whole shot, from its marker to the
    /// next, and its place among the rows is the shots' order, which the Breakdown's list changes and a drag does not.
    public var shot: ShotMark? = nil

    /// A shot's place among the shots, from 1, and its kind.
    public struct ShotMark: Equatable {
        public let number: Int
        public let kind: Breakdown.Kind
    }
}

/// A clock on a group's or a cast member use's row, as the timeline draws it.
public struct TimelineClock: Equatable {
    /// Where `clock` is written: `group.<name>.clock`, or `shape[n].clock`.
    public let address: SceneFile.Address
    /// `once`, `loop`, `ping-pong`, `hold`, or `formula`.
    public let mode: String
    /// Where its handle stands: the clock's `start`, in the scene's time.
    public let start: Double
    /// Each pass in the scene's time, the first the one `inside` is drawn on.
    public let passes: [SceneSchedule.Span]
    /// Every act of what runs on it, on the first pass: drawn solid, and not dragged here, since each is its own
    /// thing's act, which its own row drags.
    public let inside: [TimelineBar]
    /// The same acts on every later pass, mirrored within the pass on a ping-pong's back leg.
    public let ghosts: [TimelineBar]
    /// Whether the clock is one the file does not write, a shot's own, whose start is the shot's marker.
    public var made = false
    /// Whether its `start` has a handle to drag: not for a formula, which has no `start`, nor for a shot's clock,
    /// which starts where the shot does.
    public var hasHandle: Bool { mode != "formula" && !made }
    /// The handle as a bar of no length at `start`, which a drag moves as it moves a bar's body.
    public var handle: TimelineBar {
        TimelineBar(act: "clock", move: nil, entry: nil, label: "clock", kind: .moving, start: start, end: start, dark: [])
    }

    /// The ghosts of `inside` over `passes`: for pass `k ≥ 1`, each bar shifted from the first pass's start to that
    /// pass's, or on a ping-pong's back leg (odd `k`) mirrored within it, its end standing where its start stood. A
    /// ghost that starts at or past `length` is not drawn.
    public static func ghosts(of inside: [TimelineBar], passes: [SceneSchedule.Span], pingPong: Bool, length: Double) -> [TimelineBar] {
        guard let first = passes.first else { return [] }
        var out: [TimelineBar] = []
        for (k, pass) in passes.enumerated().dropFirst() {
            for bar in inside {
                let back = pingPong && k % 2 == 1
                let a = back ? pass.start + (first.end - bar.end) : pass.start + (bar.start - first.start)
                let b = back ? pass.start + (first.end - bar.start) : pass.start + (bar.end - first.start)
                guard a < length else { continue }
                out.append(TimelineBar(act: bar.act, move: nil, entry: nil, label: bar.label, kind: bar.kind, start: a, end: b, dark: []))
            }
        }
        return out
    }
}

/// One act on a row, from its start to its end.
public struct TimelineBar: Equatable {
    /// What an act does, which is what its bar is tinted by.
    public enum Kind: Equatable {
        /// `fly`, `appear`.
        case arriving
        /// `move`.
        case moving
        /// `tuck`, `exit`.
        case leaving
        /// `blink`, `type`.
        case gating
        /// The stretch a simulation moves the thing, from its `physics.from`.
        case simulating
    }

    /// The act's key: `fly`, `move`, `blink` and so on.
    public let act: String
    /// For a move or an accent, its place among the thing's moves or accents.
    public let move: Int?
    /// For a move or accent written in a list, its entry in the file's list (`move[1]` is 1); nil for an act written as one
    /// table. It is what the inspector's Acts pane tells the act's row by.
    public let entry: Int?
    /// What the bar says where it fits: the act's name, `move 2` or `accent 2` where there are several.
    public let label: String
    public let kind: Kind
    public let start: Double, end: Double
    /// For a blink, the stretches it is dark, which is what its strip draws; the last is infinite with `stay = false`.
    public let dark: [SceneSchedule.Span]
    /// The template that gives the act wholly, the thing writing none of it: such a bar is drawn hatched and does
    /// not drag, since a template is changed in the text. Nil for an act the thing writes, a key of it from a
    /// template or not.
    public var template: String? = nil
    /// The named move the act is from: such a bar is labeled with the move's name, and stands for the use, so its
    /// part is the use's key (`enter`), not the act it became (`appear`).
    public var named: SceneSchedule.Named? = nil
    /// The `go` that made the move, for a move a state gives: such a bar is labeled with the state's name, stands
    /// for the go, and does not drag, since the go and the state put it where it is.
    public var state: SceneSchedule.GoUse? = nil
}

/// One of a bar's keyframes: a time its act holds a pose at, and which of the act's times it is, which is what a drag
/// of it writes. Acts are the scene's vocabulary, so these are their poses' times and nothing more.
public struct TimelineDot: Equatable {
    public enum Pose: Equatable {
        /// Where the act begins: a fly's take-off, every other act's start.
        case start
        /// Where it ends: a fly's `land`, every other act's end.
        case end
        /// For a blink, its `n`th change between lit and dark, from 0: it goes dark at an even one, lit at an odd.
        case change(Int)
    }

    public let pose: Pose
    public let time: Double

    public init(_ pose: Pose, at time: Double) {
        self.pose = pose
        self.time = time
    }

    /// The dots of `bar` drawn at `pointsPerSecond`, each at least `gap` points from the next, earliest first: none on
    /// a bar too short to hold one, and where two crowd, the later is kept over the earlier, so a bar's end, which
    /// sets its length, is the last to go.
    public static func shown(_ bar: TimelineBar, pointsPerSecond: Double, gap: Double) -> [TimelineDot] {
        let dots = bar.dots
        guard let first = dots.first, let last = dots.last, (last.time - first.time) * pointsPerSecond >= gap else { return [] }
        var kept: [TimelineDot] = []
        for dot in dots.reversed() {
            if let next = kept.last, (next.time - dot.time) * pointsPerSecond < gap { continue }
            kept.append(dot)
        }
        return kept.reversed()
    }
}

extension TimelineBar {
    /// The act's keyframes, earliest first: a fly's take-off and `land`; the start and end of an `appear`, a step of a
    /// `move`, a `tuck`, an `exit` and a `type`; a blink's every change of dark and lit, the last dark of one that never
    /// relights having no end.
    public var dots: [TimelineDot] {
        guard act == "blink" else { return [TimelineDot(.start, at: start), TimelineDot(.end, at: end)] }
        var dots: [TimelineDot] = []
        for spell in dark {
            dots.append(TimelineDot(.change(dots.count), at: spell.start))
            if spell.end.isFinite { dots.append(TimelineDot(.change(dots.count), at: spell.end)) }
        }
        return dots
    }
}

/// The timeline's rows: one per shape and group the scene file writes, in the file's order, groups holding their
/// children.
public enum TimelineRows {
    /// The rows of a schedule, top to bottom. A thing in no group stands in the order of the file's shapes, which is
    /// the draw order, back to front; a group stands where its first shape at any depth stands, its children under it
    /// in the same order, and a group with nothing in it comes last among its siblings. `file` names the rows; without
    /// one (a `.json` scene) a shape is named by its kind. With a `breakdown`, the rows in no group are its shots, one
    /// a shot in the shots' order: the shot's own group where it holds things, with them under it, and a row made
    /// from the shot alone for a camera or footage shot and one still empty.
    public static func make(_ schedule: SceneSchedule, file: SceneFile?, breakdown: Breakdown? = nil) -> [TimelineRow] {
        // One written row per address: the first of a thing's copies, or the thing with none. A copy of a group
        // after the first draws again what the file writes once, so nothing inside one has a row of its own.
        var copiesOf: [SceneFile.Address: [SceneSchedule.Item]] = [:]
        var written: [SceneSchedule.Item] = []
        for item in schedule.items where !item.inLaterCopy {
            if copiesOf[item.address] == nil { written.append(item) }
            copiesOf[item.address, default: []].append(item)
        }
        var children: [SceneFile.Address?: [SceneSchedule.Item]] = [:]
        for item in written { children[item.parent, default: []].append(item) }

        // Where each thing stands in the file's order: a shape's index, a group's first shape's at any depth.
        var placeOf: [SceneFile.Address: Double] = [:]
        func place(_ item: SceneSchedule.Item) -> Double {
            if let p = placeOf[item.address] { return p }
            var p: Double
            if case .group = item.kind {
                p = (children[item.address] ?? []).map(place).min() ?? .infinity
            } else {
                p = Double(shapeIndex(item.address) ?? Int.max)
            }
            placeOf[item.address] = p
            return p
        }
        func ordered(_ items: [SceneSchedule.Item]) -> [SceneSchedule.Item] {
            items.sorted { (place($0), $0.address.description) < (place($1), $1.address.description) }
        }

        var rows: [TimelineRow] = []
        func add(_ item: SceneSchedule.Item, depth: Int) {
            let inside = children[item.address] ?? []
            let copies = item.copy == nil ? [] : copiesOf[item.address] ?? []
            var opens = false
            if case .group = item.kind { opens = !inside.isEmpty }
            if copies.isEmpty {
                rows.append(row(item, depth: depth, opens: opens, file: file, length: schedule.length))
            } else {
                // The written row draws the first copy's bars, which its keys describe, over the life of them all.
                let named = name(item, file: file)
                var top = row(item, depth: depth, opens: true, file: file, length: schedule.length)
                top.arrives = copies.map(\.arrives).min() ?? item.arrives
                top.leaves = copies.map(\.leaves).max() ?? item.leaves
                rows.append(top)
                let id = hasID(item, file: file)
                for (k, copy) in copies.enumerated() {
                    // A copy over a list is named by its row, its first field written out, or its item.
                    let label = copy.copy?.label ?? (id ? "\(named)-\(k + 1)" : "\(named) #\(k + 1)")
                    var r = row(copy, depth: depth + 1, opens: false, file: file, name: label, length: schedule.length)
                    r.copy = k
                    rows.append(r)
                }
            }
            for child in ordered(inside) { add(child, depth: depth + 1) }
        }
        guard let breakdown else {
            for item in ordered(children[nil] ?? []) { add(item, depth: 0) }
            return rows
        }
        let top = children[nil] ?? []
        for shot in breakdown.shots {
            let at = rows.count
            if let item = top.first(where: { $0.address == shot.address }) {
                add(item, depth: 0)
                rows[at].clock?.made = true
            } else {
                rows.append(TimelineRow(address: shot.address, depth: 0, name: shot.name, opens: false, parent: nil,
                                        arrives: shot.start, leaves: shot.end, bars: [], gates: []))
            }
            rows[at].arrives = shot.start
            rows[at].leaves = shot.end
            rows[at].shot = TimelineRow.ShotMark(number: shot.number, kind: shot.kind)
        }
        // Whatever else stands in no group, which a breakdown that reads has none of, follows the shots.
        let shots = Set(breakdown.shots.map(\.address))
        for item in ordered(top) where !shots.contains(item.address) { add(item, depth: 0) }
        return rows
    }

    /// The rows that start closed: each written row with copy rows under it, so a thing copied sixteen times is one
    /// row until it is opened; and every shot's row but the chosen shot's, so a long video is one row a shot.
    public static func foldedAtFirst(_ rows: [TimelineRow], chosen: String? = nil) -> Set<SceneFile.Address> {
        let open = chosen.map { TimelineShots.address($0) }
        return Set(rows.filter { $0.copy != nil || ($0.shot != nil && $0.address != open) }.map(\.address))
    }

    /// Whether its copies are named by an id: a group's name, or a shape's or a use's `id`, its own or its template's.
    static func hasID(_ item: SceneSchedule.Item, file: SceneFile?) -> Bool {
        if case .group = item.kind { return true }
        guard let file else { return false }
        if let id = file.value(at: item.address + "id") as? String { return !id.isEmpty }
        guard let like = file.value(at: item.address + "like") as? String else { return false }
        return !((file.value(at: SceneFile.Address([.key("template"), .key(like), .key("id")])) as? String) ?? "").isEmpty
    }

    /// The rows that show with the groups in `closed` closed: none of what is in a closed group, at any depth.
    public static func visible(_ rows: [TimelineRow], closed: Set<SceneFile.Address>) -> [TimelineRow] {
        guard !closed.isEmpty else { return rows }
        var out: [TimelineRow] = []
        var hiddenBelow: Int?
        for r in rows {
            if let d = hiddenBelow {
                if r.depth > d { continue }
                hiddenBelow = nil
            }
            out.append(r)
            if r.opens, closed.contains(r.address) { hiddenBelow = r.depth }
        }
        return out
    }

    /// A shape's place among the shapes of its list: `shape[7]` is 7, a lone `[shape]` is 0, and a shot's
    /// `shot.<name>.shape[7]` is 7 among that shot's.
    static func shapeIndex(_ address: SceneFile.Address) -> Int? {
        if let (_, n, _) = ShapeList.under(address) { return n }
        // A lone `[shape]` table has no place written.
        return ShapeList.isList(address) ? 0 : nil
    }

    static func row(_ item: SceneSchedule.Item, depth: Int, opens: Bool, file: SceneFile?, name named: String? = nil, length: Double = .infinity) -> TimelineRow {
        var bars: [TimelineBar] = [], gates: [TimelineBar] = []
        var ofState: [String: Int] = [:]
        for act in item.acts {
            if let state = act.state {
                // A move a go made: labeled with its state, numbered where the thing has several bars of one state.
                let several = item.acts.filter { $0.state?.state == state.state }.count > 1
                ofState[state.state, default: 0] += 1
                let label = several ? "\(state.state) \(ofState[state.state]!)" : state.state
                bars.append(TimelineBar(act: act.name, move: nil, entry: nil, label: label, kind: .moving,
                                        start: act.start, end: act.end, dark: act.dark, state: state))
                continue
            }
            var entry: Int?
            if let last = act.address?.steps.last, case .index(let i) = last { entry = i }
            if let named = act.named { entry = named.index }
            // Numbered by the entry the file writes, as the Acts pane's row is, where the thing has several.
            // A go's moves are labeled with their states, so they count for none of these.
            let several = ["move", "accent", "draw"].contains(act.name) && item.acts.filter { $0.name == act.name && $0.state == nil }.count > 1
            let word = act.named?.move ?? act.name
            let label = several ? "\(word) \((entry ?? act.move ?? 0) + 1)" : word
            // A named move's bar is its use's, so the template that gives it is the one that writes the use.
            let template = file.flatMap { Acting.source(act.named?.key ?? act.name, of: item.address, in: $0)?.1 }
            let bar = TimelineBar(act: act.name, move: act.move, entry: entry, label: label, kind: kind(of: act.name),
                                  start: act.start, end: act.end, dark: act.dark, template: template, named: act.named)
            if bar.kind == .gating { gates.append(bar) } else { bars.append(bar) }
        }
        if let span = item.simulation {
            bars.append(TimelineBar(act: "physics", move: nil, entry: nil, label: "physics", kind: .simulating,
                                    start: span.start, end: span.end, dark: []))
        }
        var row = TimelineRow(address: item.address, depth: depth, name: named ?? name(item, file: file), opens: opens, parent: item.parent,
                              arrives: item.arrives, leaves: item.leaves, bars: bars, gates: gates, hidden: item.hidden, locked: item.locked, framed: item.framed)
        row.timeMap = item.timeMap
        row.rate = item.underFormula ? nil : item.timeMap?.rate ?? 1
        if let c = item.clock { row.clock = clock(c, under: item.timeMap, length: length) }
        return row
    }

    /// A schedule's clock as its row draws it: its acts on the first pass, tinted as their kinds are, and their
    /// ghosts on the later passes; its handle at its `start`, taken to the scene's time by the clocks above it.
    static func clock(_ c: SceneSchedule.Clock, under map: SceneSchedule.TimeMap?, length: Double) -> TimelineClock {
        let inside = c.inside.map { act in
            TimelineBar(act: act.name, move: nil, entry: nil, label: act.named?.move ?? act.name, kind: kind(of: act.name),
                        start: act.start, end: act.end, dark: [])
        }
        return TimelineClock(address: c.address, mode: c.mode, start: map.map { $0.scene(c.start) } ?? c.start, passes: c.passes, inside: inside,
                             ghosts: TimelineClock.ghosts(of: inside, passes: c.passes, pingPong: c.mode == "ping-pong", length: length))
    }

    static func kind(of act: String) -> TimelineBar.Kind {
        switch act {
        case "fly", "appear": return .arriving
        case "move", "accent", "draw": return .moving
        case "tuck", "exit": return .leaving
        default: return .gating
        }
    }

    /// A row's name: a shape's `id` where it has one, else its kind, followed for a `text` or a `pill` by its words;
    /// a group's name; a cast member's use, the cast member's name. A key the shape's template gives counts as the shape's.
    public static func name(_ item: SceneSchedule.Item, file: SceneFile?) -> String {
        switch item.kind {
        // A group's copies are named `ring-1` and on; the row is the group the file writes.
        case .group(let name):
            if item.address.steps.count == 2, case .key(let written) = item.address.steps[1] { return written }
            return name
        case .castMember(_, let member): return member
        case .shape(let kind):
            func key(_ k: String) -> String? {
                guard let file else { return nil }
                if let own = file.value(at: SceneFile.Address(item.address.steps + [.key(k)])) as? String { return own }
                guard let like = file.value(at: SceneFile.Address(item.address.steps + [.key("like")])) as? String else { return nil }
                return file.value(at: SceneFile.Address([.key("template"), .key(like), .key(k)])) as? String
            }
            if let id = key("id"), !id.isEmpty { return id }
            let words = kind == "text" ? key("text") : kind == "pill" ? key("word") : nil
            guard let words, !words.isEmpty else { return kind }
            return "\(kind) \u{201C}\(words)\u{201D}"
        }
    }
}
