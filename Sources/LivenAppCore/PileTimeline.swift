// A pile on the timeline. Its scene file says nothing but times and cells, so the timeline is the whole of its
// editing: a row per window, "window 1" to "window 6", each with a bar from its take-off to its `land`, and the
// pile's `snap`, `until` and the fade's end as markers on the ruler where a scene's beats stand. A window's bar,
// dragged by its body or by either dot, writes that window's entry of `lands` (its flight is the choreography's
// constant, so the take-off moves with it); a marker writes `snap`, `until`, or `fade` as the length past `until`.
// Each is one edit, to two places, through the one edit path, and what the engine makes of it is drawn as the drag
// goes. A land is kept from taking off before 0, and the other times from coming before 0 or before what they follow.
// The rows and markers are the timeline's own types, so they draw, pick and snap as a scene's do; the window that
// shows them says which edits a pile's parts make.

import Foundation
import LivenKit

public enum PileTimeline {
    /// The markers' names, as the ruler shows them and the parts name them.
    public static let snap = "snap", until = "until", fade = "fade"

    /// Where the file writes a window's land: `lands[i]`.
    public static func address(window i: Int) -> SceneFile.Address { SceneFile.Address([.key("lands"), .index(i)]) }

    /// The window a part names, where it is one of a pile's bars.
    public static func window(of part: TimelinePart) -> Int? {
        guard case .act(let thing, "land", nil) = part, thing.steps.count == 2, thing.steps[0] == .key("lands"),
              case .index(let i) = thing.steps[1] else { return nil }
        return i
    }

    /// The rows: one per window, in pile order, each with its flight in as one bar from its take-off to its land. A
    /// window stays in the frame until the fade has ended.
    public static func rows(_ schedule: PileSchedule) -> [TimelineRow] {
        schedule.windows.map { w in
            let bar = TimelineBar(act: "land", move: nil, entry: nil, label: "land", kind: .arriving, start: w.takeOff, end: w.land, dark: [])
            return TimelineRow(address: address(window: w.index), depth: 0, name: "window \(w.index + 1)", opens: false, parent: nil,
                               arrives: w.takeOff, leaves: schedule.fadeEnd, bars: [bar], gates: [])
        }
    }

    /// The ruler's markers, earliest first: `snap`, `until`, and `fade` at the fade's end.
    public static func markers(_ schedule: PileSchedule) -> [SceneSchedule.Beat] {
        [(snap, schedule.snap), (until, schedule.until), (fade, schedule.fadeEnd)]
            .map { SceneSchedule.Beat(name: $0.0, time: $0.1) }
            .sorted { $0.time < $1.time }
    }

    /// A drag of a window's bar by its body, or an arrow on it, by `delta` seconds: its land moved, not so far that
    /// it takes off before 0.
    public static func move(_ part: TimelinePart, by delta: Double, schedule: PileSchedule) -> Result<Edit, Placing.Refusal> {
        guard let i = window(of: part), i < schedule.windows.count else {
            return .failure(Placing.Refusal(message: "This is not one of the pile's windows"))
        }
        return .success(land(i, at: schedule.windows[i].land + delta, schedule: schedule))
    }

    /// A drag of one of a window's dots to `time`: its land, or its take-off, which puts its land a flight later.
    public static func drag(_ part: TimelinePart, dot: TimelineDot, to time: Double, schedule: PileSchedule) -> Result<Edit, Placing.Refusal> {
        guard let i = window(of: part), i < schedule.windows.count else {
            return .failure(Placing.Refusal(message: "This is not one of the pile's windows"))
        }
        switch dot.pose {
        case .start: return .success(land(i, at: time + schedule.flight, schedule: schedule))
        case .end: return .success(land(i, at: time, schedule: schedule))
        case .change: return .failure(Placing.Refusal(message: "A window's dots are its take-off and its land"))
        }
    }

    /// Window `i`'s land written as `time`, to two places, no earlier than a flight after 0.
    static func land(_ i: Int, at time: Double, schedule: PileSchedule) -> Edit {
        let value = Placing.hundredths(max(time, schedule.flight))
        return Edit("Window \(i + 1) Land", needs: ["lands"]) { file in
            try file.set(value, at: address(window: i))
        }
    }

    /// A drag of a marker, or an arrow on it, to `time`: `snap` or `until` written as the time, not before 0, `until`
    /// not before `snap`; the fade's end written as `fade`, its length past `until`, not under 0.
    public static func moveMarker(_ name: String, to time: Double, schedule: PileSchedule) -> Result<Edit, Placing.Refusal> {
        switch name {
        case snap:
            let value = Placing.hundredths(max(time, 0))
            return .success(Edit("Snap", needs: ["snap"]) { try $0.set(value, at: "snap") })
        case until:
            let value = Placing.hundredths(max(time, schedule.snap, 0))
            return .success(Edit("Until", needs: ["until"]) { try $0.set(value, at: "until") })
        case fade:
            let value = Placing.hundredths(max(time - schedule.until, 0))
            return .success(Edit("Fade") { try $0.set(value, at: "fade") })
        default:
            return .failure(Placing.Refusal(message: "A pile's markers are snap, until and fade"))
        }
    }

    /// An arrow with a pile's part selected: a window's land or a marker moved by `delta`.
    public static func nudge(_ part: TimelinePart, by delta: Double, schedule: PileSchedule) -> Result<Edit, Placing.Refusal> {
        if case .beat(let name) = part, let marker = markers(schedule).first(where: { $0.name == name }) {
            return moveMarker(name, to: marker.time + delta, schedule: schedule)
        }
        return move(part, by: delta, schedule: schedule)
    }

    /// Why a part of a pile cannot be removed: its times are its whole file.
    public static let unremovable = Placing.Refusal(message: "A pile's windows and times are moved, not removed")

    /// The part against a pile drawn anew: a window's bar or a marker while the pile has it; nil, dropped, otherwise.
    /// A window is no thing on the canvas, so its part stands without a selection.
    public static func resolved(_ part: TimelinePart?, schedule: PileSchedule) -> TimelinePart? {
        guard let part else { return nil }
        if let i = window(of: part) { return i < schedule.windows.count ? part : nil }
        if case .beat(let name) = part { return markers(schedule).contains { $0.name == name } ? part : nil }
        return nil
    }

    // MARK: cells

    /// Where a cell a pile needs comes from.
    public enum Given: Equatable {
        /// The bindings beside the scene name it.
        case bindings
        /// The scene's own `[cells]` names it.
        case scene
        /// Nothing names it, so it is drawn as a stand-in.
        case none

        /// What the Document pane says beside the cell's name.
        public var text: String {
            switch self {
            case .bindings: return "from the bindings"
            case .scene: return "from the movie"
            case .none: return "not given"
            }
        }
    }

    /// The five cells a pile needs, each with where it comes from: the bindings first, as the engine reads them,
    /// then the scene's own `[cells]`.
    public static func cells(in file: SceneFile?, bindings: Bindings) -> [(name: String, given: Given)] {
        let own = (file?.value(at: "cells") as? [String: Any]) ?? [:]
        return PileSchedule.cells.map { name in
            (name, bindings.cells[name] != nil ? .bindings : own[name] != nil ? .scene : .none)
        }
    }

    /// The line under the cells: what a missing one means, or that the bindings give them all.
    public static func cellsNote(_ cells: [(name: String, given: Given)]) -> String {
        let missing = cells.filter { $0.given == .none }.map(\.name)
        if missing.isEmpty { return "The pile's four slots and its tray are all given." }
        return "Bindings beside the movie give \(missing.joined(separator: ", ")): until then each is drawn as a stand-in."
    }
}
