// A scene's named moments: the entries of its `[stills]` table, each a name and a time, made and changed as a beat
// is. Add Still names one `still`, then `still2` and so on, at the playhead, to two places and not below 0, starting
// `[stills]` where the file has none. Moving one writes its time in the terms it is written in: a number stays a
// number, and a still on a beat keeps the beat and changes the offset, so it still follows the beat. Renaming changes
// the key in place; nothing else in a scene names a still. A name is letters, digits and `_`, as a beat's is. Each
// is one edit.

import Foundation
import LivenKit

public enum Stills {
    static func address(_ name: String) -> SceneFile.Address { SceneFile.Address([.key("stills"), .key(name)]) }

    /// The names the file writes under `[stills]`, sorted.
    public static func names(in file: SceneFile) -> [String] {
        ((file.value(at: "stills") as? [String: Any]) ?? [:]).keys.sorted()
    }

    /// A still's time as the file writes it, for a field or a list: `1.2`, `land`, `land+0.25`.
    public static func text(of name: String, in file: SceneFile) -> String {
        TimeText.text(file.value(at: address(name)))
    }

    /// The second a still names, read from the file: its number, or its beat's seconds and the offset. Nil where the
    /// file has no such still, or its time is not one, or names a beat the file does not write.
    public static func time(of name: String, in file: SceneFile) -> Double? {
        time(at: address(name), in: file)
    }

    /// The second the time at `at` names: its number, or its beat's seconds and the offset.
    static func time(at: SceneFile.Address, in file: SceneFile) -> Double? {
        switch TimelineTime(file.value(at: at)) {
        case .seconds(let s)?: return s
        case .beat(let beat, let offset)?: return TimelineBeats.beats(in: file)[beat].map { $0 + offset }
        case nil: return nil
        }
    }

    /// Why `name` cannot name a still, or nil: it is empty, holds something other than letters, digits and `_`, or
    /// is taken by another still.
    public static func refusal(of name: String, in file: SceneFile, renaming old: String? = nil) -> Placing.Refusal? {
        if name.isEmpty { return Placing.Refusal(message: "A still needs a name") }
        if !name.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) {
            return Placing.Refusal(message: "A still's name is letters, digits and `_`")
        }
        if name != old, file.value(at: address(name)) != nil {
            return Placing.Refusal(message: "There is a still named `\(name)` already")
        }
        return nil
    }

    /// The name Add Still gives: `still`, else `still2`, `still3` and so on, the first the file does not have.
    public static func freshName(in file: SceneFile) -> String {
        if file.value(at: address("still")) == nil { return "still" }
        var n = 2
        while file.value(at: address("still\(n)")) != nil { n += 1 }
        return "still\(n)"
    }

    /// Add Still: a still at `time` (to two places, not below 0) under `name`.
    public static func add(_ name: String, at time: Double) -> Edit {
        Edit("Add Still") { file in
            if let refusal = refusal(of: name, in: file) { throw refusal }
            try file.set(Placing.hundredths(max(time, 0)), at: address(name))
        }
    }

    /// Move Still: the still `delta` seconds later, in the terms its time is written in, not before 0.
    public static func move(_ name: String, by delta: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        let at = address(name)
        guard file.value(at: at) != nil else { return .failure(Placing.Refusal(message: "The file has no still `\(name)`")) }
        return move(at: at, by: delta, in: file, title: "Move Still",
                    unread: "The still `\(name)` is timed to something the file does not write: change it in the text")
    }

    /// The time at `at` moved `delta` seconds later, in the terms it is written in, not before 0: what Move Still and
    /// Move Go write. `unread` is the refusal where the time is not one, or names a beat the file does not write.
    static func move(at: SceneFile.Address, by delta: Double, in file: SceneFile, title: String, unread: String) -> Result<Edit, Placing.Refusal> {
        guard let written = TimelineTime(file.value(at: at)), let time = time(at: at, in: file) else {
            return .failure(Placing.Refusal(message: unread))
        }
        let d = max(delta, -time)
        return .success(Edit(title, needs: [at]) { file in try file.set(written.moved(by: d).written, at: at) })
    }

    /// Rename Still: the key renamed in place.
    public static func rename(_ old: String, to name: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if file.value(at: address(old)) == nil { return .failure(Placing.Refusal(message: "The file has no still `\(old)`")) }
        if let refusal = refusal(of: name, in: file, renaming: old) { return .failure(refusal) }
        return .success(Edit("Rename Still", needs: [address(old)]) { file in
            if name == old { return }
            try file.rename(at: address(old), to: name)
        })
    }

    /// Remove Still: its key taken out of `[stills]`.
    public static func remove(_ name: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        let at = address(name)
        guard file.value(at: at) != nil else { return .failure(Placing.Refusal(message: "The file has no still `\(name)`")) }
        return .success(Edit("Remove Still", needs: [at]) { try $0.remove(at: at) })
    }

    /// The still a frame of the scene is, where one of them names it: the earliest whose time falls on that frame.
    public static func still(onFrame frame: Int, of stills: [SceneSchedule.Still], fps: Double) -> SceneSchedule.Still? {
        stills.first { Int(($0.time * fps).rounded()) == frame }
    }
}
