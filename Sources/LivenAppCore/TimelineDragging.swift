// What a drag on a bar writes. A drag on a bar's body moves the act in time, in the terms its time is written in: a
// number stays a number; a beat, or a beat and an offset, keeps the beat and changes the offset; a `tuck` with no `at`
// is timed to `snap` and gains `at = "snap+…"`. A drag never ties a bar to a beat or unties it. A drag on a bar's end
// writes the key that sets its length: a fly's `flight` from its start, an appear's `dur` as the span over 1.2, a
// move's, tuck's or exit's `dur`, a type's `dur` or `cps`, whichever the file has; a blink has no end to drag. Every
// value is written to two places, a length never under 0.01, in the act's own table, under the inspector's names for
// the same keys ("Move At", "Fly Flight").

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
        /// The end that sets its length: a fly's start, every other act's end.
        case end
    }

    /// Whether an act has an end to drag: all but a blink, whose length is its `on`, `off` and `count`.
    public static func hasEnd(_ act: String) -> Bool { act != "blink" }

    /// The time where the bar's end handle stands: a fly's start, every other act's end.
    public static func handleTime(of bar: TimelineBar) -> Double { bar.act == "fly" ? bar.start : bar.end }

    /// The act a part names, in the file, as the inspector's Acts pane has it; or why it does not drag.
    static func row(_ part: TimelinePart, in file: SceneFile) -> Result<(Acting.Row, SceneFile.Address), Placing.Refusal> {
        guard case .act(let thing, _, _) = part, let row = part.actsRow(in: file) else {
            return .failure(Placing.Refusal(message: "This act is not written in the scene file"))
        }
        if let template = row.template {
            return .failure(Placing.Refusal(message: "The `\(row.act)` is from template `\(template)`: change it there, in the text"))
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
        Acting.keys(of: act).first { $0.name == key }?.label ?? Acting.title(key)
    }

    /// A drag of the bar's body by `delta` seconds: the act's time key moved in the terms it is written in, named as
    /// the inspector names that key ("Move At", "Fly Land"). The act is kept from starting before 0.
    public static func move(_ part: TimelinePart, bar: TimelineBar, by delta: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        switch row(part, in: file) {
        case .failure(let refusal): return .failure(refusal)
        case .success(let (row, thing)):
            let key = Acting.timeKey(row.act)
            // Where the act's time stands: a fly's `land` is its end; every other act's `at` is at or before its start.
            let least = -(row.act == "fly" ? bar.end : bar.start)
            let d = max(delta, least)
            return .success(Edit("\(Acting.title(row.act)) \(label(key, of: row.act))", needs: [thing]) { file in
                let at = row.address + key
                // A tuck with no `at` is timed to `snap`.
                let unsaid: Any? = row.act == "tuck" ? "snap" : nil
                let said = given(key, of: row, thing: thing, in: file) ?? unsaid
                guard let time = TimelineTime(said) else {
                    throw Placing.Refusal(message: "The `\(row.act)`'s `\(key)` is not a time to move")
                }
                try file.set(time.moved(by: d).written, at: at)
            })
        }
    }

    /// A drag of the bar's end handle to `time`: the key that sets the act's length, named as the inspector names it
    /// ("Move Duration", "Fly Flight").
    public static func size(_ part: TimelinePart, bar: TimelineBar, to time: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        switch row(part, in: file) {
        case .failure(let refusal): return .failure(refusal)
        case .success(let (row, thing)):
            func length(_ x: Double) -> Any { Placing.hundredths(max(x, 0.01)) }
            let key: String, value: (SceneFile) throws -> Any
            switch row.act {
            case "fly":
                key = "flight"
                value = { _ in length(bar.end - time) }
            case "appear":
                key = "dur"
                value = { _ in length((time - bar.start) / 1.2) }
            case "move", "tuck", "exit":
                key = "dur"
                value = { _ in length(time - bar.start) }
            case "type":
                let span = bar.end - bar.start, wanted = max(time - bar.start, 0.01)
                guard span > 0 else {
                    return .failure(Placing.Refusal(message: "A line of one character has no length to drag"))
                }
                key = given("dur", of: row, thing: thing, in: file) != nil ? "dur" : "cps"
                value = { file in
                    if key == "dur" {
                        guard let dur = number(given("dur", of: row, thing: thing, in: file)) else {
                            throw Placing.Refusal(message: "The `type`'s `dur` is not a number")
                        }
                        return length(dur * wanted / span)
                    }
                    let cps = number(given("cps", of: row, thing: thing, in: file)) ?? 20
                    return Placing.hundredths(cps * span / wanted)
                }
            default:
                return .failure(Placing.Refusal(message: "A blink's length is its On, Off and Count, in the inspector"))
            }
            return .success(Edit("\(Acting.title(row.act)) \(label(key, of: row.act))", needs: [thing]) { file in
                try file.set(try value(file), at: row.address + key)
            })
        }
    }
}

/// A number the file holds, whole or not.
private func number(_ value: Any?) -> Double? {
    if let i = value as? Int { return Double(i) }
    return value as? Double
}
