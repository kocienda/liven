// What a click on the timeline selects. The things it selects are the canvas's own `Selection`: a row's name selects
// its thing as a click on the canvas does, at the level of the group the row is in, Shift adding within that level.
// Beside the things the timeline selects a part, one act of a thing or one beat, which the window holds next to the
// selection: a click on a bar selects its thing and that act; a click on a beat's marker selects the beat and leaves
// the things as they were. Any other click, on the canvas, on a row's name or on empty timeline, drops the part, and
// a click on empty rows clears the selection as empty canvas does. While a part is selected, Delete and the arrows
// act on it and not on the thing.

import LivenKit

/// A part of the scene the timeline selects beside the things: one act of a thing, or a beat.
public enum TimelinePart: Equatable {
    /// An act of the thing at `thing`: its key, and for a move written in a list, its entry there.
    case act(thing: SceneFile.Address, act: String, entry: Int?)
    /// A beat of the `[beats]` table, by name.
    case beat(String)
    /// A still of the `[stills]` table, by name.
    case still(String)
    /// The movie's `poster`: its tag on the ruler.
    case poster
    /// A `go` of the scene, by its place among the gos: what a bar it made and its marker on the ruler select.
    case go(Int)
    /// The stretch the simulation moves the thing at `thing`: its `physics` bar.
    case simulation(thing: SceneFile.Address)
    /// The `start` of the clock of the group or cast member use at `thing`: the handle on its row.
    case clock(thing: SceneFile.Address)

    /// The part a bar on a row is: for a named move's bar, the use (`enter`, `accent` at its entry), not the act it
    /// became.
    public static func of(_ bar: TimelineBar, on row: TimelineRow) -> TimelinePart {
        if bar.kind == .simulating { return .simulation(thing: row.address) }
        if let state = bar.state { return .go(state.go) }
        if let named = bar.named { return .act(thing: row.address, act: named.key, entry: named.index) }
        return .act(thing: row.address, act: bar.act, entry: bar.entry)
    }

    /// Whether this part is the bar on the row.
    public func names(_ bar: TimelineBar, on row: TimelineRow) -> Bool { self == .of(bar, on: row) }

    /// The part against a new drawing: a beat or a still while its table still has it, a go while there is a go at
    /// its place; an act while its thing is the one selected and still has the act. Nil, dropped, otherwise.
    public func resolved(rows: [TimelineRow], beats: [SceneSchedule.Beat], stills: [SceneSchedule.Still] = [],
                         goes: [SceneSchedule.Go] = [], poster: Double? = nil, selection: Selection) -> TimelinePart? {
        switch self {
        case .beat(let name):
            return beats.contains { $0.name == name } ? self : nil
        case .still(let name):
            return stills.contains { $0.name == name } ? self : nil
        case .poster:
            return poster == nil ? nil : self
        case .go(let k):
            return goes.contains { $0.index == k } ? self : nil
        case .simulation(let thing):
            guard selection.addresses == [thing], let row = rows.first(where: { $0.address == thing }) else { return nil }
            return row.bars.contains { $0.kind == .simulating } ? self : nil
        case .clock(let thing):
            guard selection.addresses == [thing], let row = rows.first(where: { $0.address == thing }) else { return nil }
            return row.clock?.hasHandle == true ? self : nil
        case .act(let thing, _, _):
            guard selection.addresses == [thing], let row = rows.first(where: { $0.address == thing }) else { return nil }
            return (row.bars + row.gates).contains { names($0, on: row) } ? self : nil
        }
    }

    /// The act's row in the inspector's Acts pane, which a click on its bar opens.
    public func actsRow(in file: SceneFile) -> Acting.Row? {
        guard case .act(let thing, let act, let entry) = self else { return nil }
        return Acting.rows(of: thing, in: file).first { $0.act == act && $0.index == entry }
    }
}

/// The timeline's clicks, as each changes the selection and the selected part.
public enum TimelinePicking {
    /// A click on a row's name: its thing chosen as on the canvas, at the level of the group it is in. The part is
    /// dropped. A locked row is not chosen, and says why; nothing changes.
    @discardableResult
    public static func row(_ row: TimelineRow, shift: Bool, selection: inout Selection, part: inout TimelinePart?) -> Placing.Refusal? {
        if let refusal = locked(row) { return refusal }
        selection.choose(row.address, at: row.parent, shift: shift)
        part = nil
        return nil
    }

    /// A click on a bar: its thing alone selected, at the level of its group, and that act. A locked row's bar is
    /// not, and says why; nothing changes.
    @discardableResult
    public static func bar(_ bar: TimelineBar, on row: TimelineRow, selection: inout Selection, part: inout TimelinePart?) -> Placing.Refusal? {
        if let refusal = locked(row) { return refusal }
        selection = Selection([row.address], scope: row.parent)
        part = .of(bar, on: row)
        return nil
    }

    /// Why a row cannot be picked: it is locked.
    public static func locked(_ row: TimelineRow) -> Placing.Refusal? {
        row.locked ? Placing.Refusal(message: "`\(row.address)` is locked: unlock it with its lock to select it") : nil
    }

    /// How near its clock's handle a press on a row takes the handle, in points.
    public static let handleReach = 4.0

    /// Whether a press at `x` on the row takes its clock's handle, which it does before any bar under it.
    public static func onHandle(_ row: TimelineRow, at x: Double, scale: TimelineScale) -> Bool {
        guard let clock = row.clock, clock.hasHandle else { return false }
        return abs(scale.x(of: clock.start) - x) <= handleReach
    }

    /// A press on a clock's handle: its thing alone selected, at the level of its group, and the clock's start. A
    /// locked row's is not, and says why; nothing changes.
    @discardableResult
    public static func clock(on row: TimelineRow, selection: inout Selection, part: inout TimelinePart?) -> Placing.Refusal? {
        if let refusal = locked(row) { return refusal }
        selection = Selection([row.address], scope: row.parent)
        part = .clock(thing: row.address)
        return nil
    }

    /// A click on a beat's marker: the beat, the things selected as they were.
    public static func beat(_ name: String, part: inout TimelinePart?) {
        part = .beat(name)
    }

    /// A click on a still's marker: the still, the things selected as they were.
    public static func still(_ name: String, part: inout TimelinePart?) {
        part = .still(name)
    }

    /// A click on the poster's tag: the poster, the things selected as they were.
    public static func poster(part: inout TimelinePart?) {
        part = .poster
    }

    /// A click on a go's marker: the go, the things selected as they were.
    public static func go(_ k: Int, part: inout TimelinePart?) {
        part = .go(k)
    }

    /// A click on empty rows: nothing selected, as on empty canvas, and no part.
    public static func empty(selection: inout Selection, part: inout TimelinePart?) {
        selection = Selection()
        part = nil
    }
}
