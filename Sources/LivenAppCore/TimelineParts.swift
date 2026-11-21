// What Delete and the arrows do while the timeline has an act, a beat or a still selected beside the things: Delete
// removes that act ("Remove Move", as the inspector's Acts pane does), that beat ("Remove Beat") or that still
// ("Remove Still"), never the shape; ← and → move it by 0.01 s, 0.1 s with Shift, as a drag would, saved at once. A
// template's act is refused in the inspector's words, and a beat something still names is refused by the engine, in
// its words, when the change is drawn. With no part selected, both keys are the canvas's.

import Foundation
import LivenKit

public enum TimelineParts {
    /// How far an arrow moves the part: a hundredth of a second, a tenth with Shift.
    public static func step(shift: Bool) -> Double { shift ? 0.1 : 0.01 }

    /// What the scene's line says where the timeline has no rows, or cannot change the file, or nil: a pile's
    /// windows are not shapes and acts, and a `.json` scene is read and never written.
    public static func note(isScene: Bool, writable: Bool) -> String? {
        if !isScene { return "A pile has no rows: its windows land at `lands`, in the text" }
        if !writable { return "A .json scene is read, not written: change it in its text" }
        return nil
    }

    /// Delete with the part selected: Remove Move (and so on) through the Acts pane's edit, or Remove Beat.
    public static func remove(_ part: TimelinePart, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        switch part {
        case .beat(let name):
            let at = TimelineBeats.address(name)
            guard file.value(at: at) != nil else { return .failure(Placing.Refusal(message: "The file has no beat `\(name)`")) }
            return .success(Edit("Remove Beat", needs: [at]) { try $0.remove(at: at) })
        case .still(let name):
            return Stills.remove(name, in: file)
        case .act(let thing, _, _):
            switch TimelineDragging.row(part, in: file) {
            case .failure(let refusal): return .failure(refusal)
            case .success(let (row, _)): return .success(Acting.remove(row, of: thing))
            }
        }
    }

    /// An arrow with the part selected: the act moved in time as a drag of its body would move it, or the beat's
    /// seconds, by `delta`.
    public static func nudge(_ part: TimelinePart, by delta: Double, rows: [TimelineRow], in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        switch part {
        case .beat(let name):
            guard let time = TimelineBeats.beats(in: file)[name] else {
                return .failure(Placing.Refusal(message: "The file has no beat `\(name)`"))
            }
            return .success(TimelineBeats.move(name, to: time + delta))
        case .still(let name):
            return Stills.move(name, by: delta, in: file)
        case .act:
            for row in rows {
                if let bar = (row.bars + row.gates).first(where: { part.names($0, on: row) }) {
                    return TimelineDragging.move(part, bar: bar, by: delta, in: file)
                }
            }
            return .failure(Placing.Refusal(message: "This act is not on the timeline"))
        }
    }
}
