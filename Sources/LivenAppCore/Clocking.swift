// The Clock section of the Arrange pane, for a lone group or cast member's use: its `clock`'s five keys, Start, Mode, Span,
// Count and Speed, or the formula a clock given by one is written as. A value equal to its default (a start of 0,
// the mode `once`, no span, no count, a speed of 1) removes its key, and the last key removed removes `clock`; Mode
// set to Once or Hold removes `count` in the same edit, since only a loop and a ping-pong count their passes.

import Foundation
import LivenKit

public enum Clocking {
    /// What the section shows of the thing's `clock`.
    public enum Shown: Equatable {
        /// It has none.
        case none
        /// Its keys, each nil where the file does not say it.
        case keys(start: TimelineTime?, span: Double?, mode: String?, count: Int?, speed: Double?)
        /// It is given by a formula, written as this text.
        case formula(String)
    }

    /// The modes the Mode pop-up offers, in its order, as the file writes them and as the pop-up says them. A group
    /// or a sprite clocked on `loop` is Director's film loop, and the pop-up says so.
    public static let modes = ["once", "loop", "ping-pong", "hold"]
    public static let modeTitles = ["Once", "Film Loop", "Ping-Pong", "Hold"]

    /// Whether the section shows for `thing`: a group, or a shape that is a cast member's use.
    public static func applies(_ thing: SceneFile.Address, in file: SceneFile) -> Bool {
        if ShapeList.isGroup(thing) { return true }
        return ShapeList.isEntry(thing) && file.value(at: thing + "cast-member") != nil
    }

    /// The thing's `clock` as the section shows it.
    public static func shown(of thing: SceneFile.Address, in file: SceneFile) -> Shown {
        switch file.value(at: thing + "clock") {
        case let text as String: return .formula(text)
        case let table as [String: Any]:
            return .keys(start: TimelineTime(table["start"]), span: number(table["span"]), mode: table["mode"] as? String,
                         count: table["count"] as? Int, speed: number(table["speed"]))
        default: return .none
        }
    }

    /// Whether Count is offered: for a loop and a ping-pong, which count their passes.
    public static func counts(_ mode: String?) -> Bool { mode == "loop" || mode == "ping-pong" }

    /// The edit a field makes: `key` (`start`, `mode`, `span`, `count` or `speed`) set to `value`, or removed where
    /// `value` is nil or the key's default, named "Clock Start" and so on. A start is seconds or a beat with an
    /// offset, as `TimelineTime` writes it; a typed start is read by `start(typed:)`.
    public static func set(_ key: String, _ value: Any?, of thing: SceneFile.Address) -> Edit {
        Edit("Clock \(Acting.title(key))", needs: [thing]) { file in
            let clock = thing + "clock"
            let now = file.value(at: clock)
            if now is String {
                throw Placing.Refusal(message: "`\(thing)`'s clock is given by a formula: change it in its Formula row")
            }
            var sets: [(String, Any)] = [], removes: [String] = []
            func put(_ k: String, _ v: Any?) {
                if let v { sets.append((k, v)) } else { removes.append(k) }
            }
            switch key {
            case "start":
                let time = TimelineTime(value)
                put("start", time == nil || time == .seconds(0) ? nil : time!.written)
            case "mode":
                let mode = value as? String
                put("mode", mode == nil || mode == "once" ? nil : mode)
                if !counts(mode) { removes.append("count") }
            case "span":
                let span = number(value)
                put("span", span.flatMap { $0 > 0 ? Placing.hundredths($0) : nil })
            case "count":
                let count = number(value).map { Int($0.rounded()) }
                put("count", count.flatMap { $0 >= 1 ? $0 : nil })
            case "speed":
                let speed = number(value)
                put("speed", speed.flatMap { $0 == 1 ? nil : Placing.hundredths($0) })
            default:
                throw Placing.Refusal(message: "A clock has no `\(key)`")
            }
            guard let table = now as? [String: Any] else {
                // No clock yet: one is written with what was set, and nothing set writes none.
                guard !sets.isEmpty else { return }
                try file.set(Dictionary(sets, uniquingKeysWith: { $1 }), at: clock)
                return
            }
            for (k, v) in sets { try file.set(v, at: clock + k) }
            for k in removes where table[k] != nil { try file.remove(at: clock + k) }
            if (file.value(at: clock) as? [String: Any])?.isEmpty == true { try file.remove(at: clock) }
        }
    }

    /// A start as typed: a number is seconds, any other text a beat with an offset (`intro+0.5`); empty is 0.
    public static func start(typed: String) -> TimelineTime? {
        let text = typed.trimmingCharacters(in: .whitespaces)
        if text.isEmpty { return .seconds(0) }
        if let s = Double(text) { return .seconds(s) }
        return TimelineTime(text)
    }

    /// The edit the Start field makes of what was typed, refused where it is no time.
    public static func setStart(typed: String, of thing: SceneFile.Address) -> Edit {
        guard let time = start(typed: typed) else {
            return Edit("Clock Start") { _ in throw Placing.Refusal(message: "`\(typed)` is not a time: write seconds, or a marker and an offset") }
        }
        return set("start", time.written, of: thing)
    }

    /// The edit the Formula row makes: the whole `clock` written as the text typed, or removed where it is emptied.
    public static func setFormula(_ typed: String, of thing: SceneFile.Address) -> Edit {
        let text = typed.trimmingCharacters(in: .whitespaces)
        return Edit("Clock Formula", needs: [thing]) { file in
            let clock = thing + "clock"
            if text.isEmpty {
                if file.value(at: clock) != nil { try file.remove(at: clock) }
            } else {
                try file.set(text, at: clock)
            }
        }
    }
}

/// A number the file holds, whole or not, or a field gives.
private func number(_ value: Any?) -> Double? {
    if let i = value as? Int { return Double(i) }
    if let d = value as? Double { return d }
    if let c = value as? CGFloat { return Double(c) }
    return nil
}
