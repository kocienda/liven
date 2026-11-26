// What the ruler writes: a beat moved, added or renamed, and the end moved. A beat is a key of `[beats]` holding
// seconds; dragging its marker writes the seconds, to two places and not below 0, and every act timed to it moves
// with it because the engine reads the file again. Add Beat names the beat `beat`, then `beat2` and so on, at the
// playhead or where the ruler was double-clicked, starting `[beats]` where the file has none. Renaming changes the
// key in place and, in the same edit, every time in the scene file that names it: each act's time on a shape, a
// group or a template, `end` and `clear`, and, for `snap`, the times that read it without naming it (a `tuck` with no
// `at`, and `clear` where the file has none). Whatever else names a beat, a prop's param say, is the engine's to
// refuse, and the app says why in its words. A name is letters, digits and `_`, since a `+` or `-` would be read as
// an offset. The end is a marker only where the file says `end`, and drags as a bar's time does.

import Foundation
import LivenKit

public enum TimelineBeats {
    /// The beats the file writes, by name: seconds.
    public static func beats(in file: SceneFile) -> [String: Double] {
        var out: [String: Double] = [:]
        for (k, v) in (file.value(at: "beats") as? [String: Any]) ?? [:] {
            if let i = v as? Int { out[k] = Double(i) } else if let d = v as? Double { out[k] = d }
        }
        return out
    }

    static func address(_ name: String) -> SceneFile.Address { SceneFile.Address([.key("beats"), .key(name)]) }

    /// Why `name` cannot name a beat, or nil: it is empty, holds something other than letters, digits and `_`, or
    /// is taken by another beat.
    public static func refusal(of name: String, in file: SceneFile, renaming old: String? = nil) -> Placing.Refusal? {
        if name.isEmpty { return Placing.Refusal(message: "A marker needs a name") }
        if !name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) {
            return Placing.Refusal(message: "A marker's name is letters, digits and `_`: a `+` or `-` would be read as an offset")
        }
        if name != old, file.value(at: address(name)) != nil {
            return Placing.Refusal(message: "There is a marker named `\(name)` already")
        }
        return nil
    }

    /// Why the beat `name` does not move on the ruler: it is written as a formula, which a dragged number would put
    /// a plain value in the place of, or as a cue, whose time is its word's. Nil for a beat of seconds.
    static func held(_ name: String, in file: SceneFile) -> Placing.Refusal? {
        if file.value(at: address(name)) is [String: Any] {
            return Placing.Refusal(message: "`beats.\(name)` lands on a word of the Sound channel: drag it onto another word")
        }
        guard let formula = FieldValue.expression(file.value(at: address(name))) else { return nil }
        return Placing.Refusal(message: "`beats.\(name)` is the formula `\(formula)`: change it in the text")
    }

    /// Move Beat: the beat's seconds, to two places, not below 0. Refused for a beat written as a formula.
    public static func move(_ name: String, to time: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = held(name, in: file) { return .failure(refusal) }
        return .success(Edit("Move Marker", needs: [address(name)]) { file in
            try file.set(Placing.hundredths(max(time, 0)), at: address(name))
        })
    }

    /// The name Add Beat gives: `beat`, else `beat2`, `beat3` and so on, the first the file does not have.
    public static func freshName(in file: SceneFile) -> String {
        if file.value(at: address("beat")) == nil { return "beat" }
        var n = 2
        while file.value(at: address("beat\(n)")) != nil { n += 1 }
        return "beat\(n)"
    }

    /// Add Beat: a beat at `time` (to two places, not below 0) under `name`.
    public static func add(_ name: String, at time: Double) -> Edit {
        Edit("Add Marker") { file in
            if let refusal = refusal(of: name, in: file) { throw refusal }
            try file.set(Placing.hundredths(max(time, 0)), at: address(name))
        }
    }

    /// Rename Beat: the key renamed in place, and every time in the scene file that names it renamed with it.
    public static func rename(_ old: String, to name: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if file.value(at: address(old)) == nil { return .failure(Placing.Refusal(message: "The file has no marker `\(old)`")) }
        if let refusal = refusal(of: name, in: file, renaming: old) { return .failure(refusal) }
        return .success(Edit("Rename Marker", needs: [address(old)]) { file in
            if name == old { return }
            for at in times(in: file) {
                guard case .beat(let beat, let offset)? = TimelineTime(file.value(at: at)), beat == old else { continue }
                try file.set(TimelineTime.beat(name, offset: offset).written, at: at)
            }
            if old == "snap" {
                // What reads `snap` without naming it is given the new name.
                if file.value(at: "clear") == nil { try file.set(name, at: "clear") }
                for at in silentTucks(in: file) { try file.set(name, at: at + "at") }
            }
            try file.rename(at: address(old), to: name)
        })
    }

    /// Every place the scene file writes a time: `end`, `clear`, and each act's time key on each shape, group and
    /// template, every entry of a list of them.
    static func times(in file: SceneFile) -> [SceneFile.Address] {
        var out: [SceneFile.Address] = ["end", "clear"]
        for table in things(in: file) {
            for act in Acting.names {
                for entry in entries(of: table + act, in: file) { out.append(entry + Acting.timeKey(act)) }
            }
        }
        return out.filter { file.value(at: $0) != nil }
    }

    /// The tucks whose time is `snap` because neither they nor their template give `at`.
    static func silentTucks(in file: SceneFile) -> [SceneFile.Address] {
        things(in: file).flatMap { thing -> [SceneFile.Address] in
            guard let tuck = file.value(at: thing + "tuck") as? [String: Any], tuck["at"] == nil else { return [] }
            // A shape's tuck merges with its template's, which is given the name in its own place.
            if let like = file.value(at: thing + "like") as? String,
               file.value(at: SceneFile.Address([.key("template"), .key(like), .key("tuck")])) != nil { return [] }
            return [thing + "tuck"]
        }
    }

    /// The shapes, groups and templates the file writes.
    static func things(in file: SceneFile) -> [SceneFile.Address] {
        let shapes = ((file.value(at: "shape") as? [Any]) ?? []).indices.map { SceneFile.Address([.key("shape"), .index($0)]) }
        let groups = ((file.value(at: "group") as? [String: Any]) ?? [:]).keys.sorted().map { SceneFile.Address([.key("group"), .key($0)]) }
        let templates = ((file.value(at: "template") as? [String: Any]) ?? [:]).keys.sorted().map { SceneFile.Address([.key("template"), .key($0)]) }
        return shapes + groups + templates
    }

    /// An act's tables: the one, or each of a list.
    static func entries(of act: SceneFile.Address, in file: SceneFile) -> [SceneFile.Address] {
        switch file.value(at: act) {
        case is [String: Any]: return [act]
        case let list as [Any]: return list.indices.compactMap { list[$0] is [String: Any] ? SceneFile.Address(act.steps + [.index($0)]) : nil }
        default: return []
        }
    }

    // MARK: the end

    /// Whether the end is a marker that drags: the file says `end`, as a time.
    public static func endDrags(in file: SceneFile) -> Bool { TimelineTime(file.value(at: "end")) != nil }

    /// A drag of the end marker by `delta` seconds, in the terms `end` is written in, the end kept after 0.
    public static func moveEnd(by delta: Double, from until: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard let time = TimelineTime(file.value(at: "end")) else {
            return .failure(Placing.Refusal(message: "The scene's length is its sprites': write End in the Property Inspector to drag it"))
        }
        let d = max(delta, 0.01 - until)
        return .success(Edit("End") { file in try file.set(time.moved(by: d).written, at: "end") })
    }
}
