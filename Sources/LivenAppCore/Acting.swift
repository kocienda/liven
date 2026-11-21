// The acts a shape or a group has, as the inspector shows and changes them. Each act's keys, with the default the
// engine gives a key the file does not say, are one table here, written after `Scene.init`, which reads them. An act
// is a row: its name and its time as written. A new act is written with the keys it needs to read and nothing else,
// at the playhead to two places, as an inline table on the thing; a second move wraps the lone one as the first of a
// list and goes after it. An act the thing's template gives is shown and not changed.

import Foundation
import LivenKit

public enum Acting {
    /// What a key of an act holds, which says how its field reads what is typed.
    public enum Holds: Equatable {
        /// Seconds, a beat's name, or a beat and an offset: written as a number when the text is one.
        case time
        case number
        /// Two numbers: an offset or a place.
        case pair
        /// One number or two: a move's `size`.
        case size
        /// On or off, with what the engine reads when the file does not say.
        case flag(Bool)
        /// A cell: a name in the bindings' cells, or four numbers.
        case cell
        /// A word.
        case word
    }

    /// A style's duration an act falls back on.
    public enum Motion: Equatable {
        case flight, tuck, move, spin
    }

    /// One key of an act.
    public struct Key: Equatable {
        public let name: String
        public let label: String
        public let holds: Holds
        /// Whether the act does not read without it.
        public let required: Bool
        /// What the engine reads when the file does not say the key, as the field's placeholder shows it.
        public let fallback: String?
        /// The style's `[motion]` duration it falls back on instead.
        public let motion: Motion?

        init(_ name: String, _ label: String, _ holds: Holds, required: Bool = false, fallback: String? = nil, motion: Motion? = nil) {
            self.name = name; self.label = label; self.holds = holds
            self.required = required; self.fallback = fallback; self.motion = motion
        }
    }

    /// The acts in the order the engine plays them.
    public static let names = ["fly", "appear", "move", "tuck", "exit", "blink", "type"]
    /// The acts a group takes.
    public static let groupNames = ["fly", "appear", "move", "exit", "blink"]

    /// An act's keys in the order the inspector shows them; a group's move takes no `stagger`, `size` or `morph`.
    public static func keys(of act: String, group: Bool = false) -> [Key] {
        switch act {
        case "fly":
            return [Key("land", "Land", .time, required: true), Key("from", "From", .pair), Key("from_at", "From At", .pair),
                    Key("flight", "Flight", .number, motion: .flight), Key("spin", "Spin", .number, motion: .spin),
                    Key("scale", "Scale", .number, fallback: "1"), Key("fade", "Fade", .number, fallback: "0")]
        case "appear":
            return [Key("at", "At", .time, required: true), Key("dur", "Duration", .number, motion: .move), Key("scale", "Scale", .number, fallback: "0.72")]
        case "move":
            let all = [Key("at", "At", .time, required: true), Key("stagger", "Stagger", .number, fallback: "0"), Key("dur", "Duration", .number, motion: .move),
                       Key("to", "To", .pair), Key("size", "Size", .size), Key("scale", "Scale", .number), Key("tilt", "Tilt", .number, fallback: "0"),
                       Key("morph", "Morph", .flag(false)), Key("fade", "Fade", .number), Key("gone", "Gone", .flag(false)), Key("arc", "Arc", .number, fallback: "0")]
            return group ? all.filter { !["stagger", "size", "morph"].contains($0.name) } : all
        case "tuck":
            return [Key("cell", "Cell", .cell, required: true), Key("at", "At", .time, fallback: "snap"), Key("stagger", "Stagger", .number, fallback: "0"),
                    Key("dur", "Duration", .number, motion: .tuck), Key("fit", "Fit", .word, fallback: "rect, width or box"), Key("light", "Light", .flag(false))]
        case "exit":
            return [Key("at", "At", .time, required: true), Key("dur", "Duration", .number, motion: .flight), Key("by", "By", .pair, fallback: "0, 0"), Key("fade", "Fade", .flag(true))]
        case "blink":
            return [Key("at", "At", .time, required: true), Key("on", "On", .number, fallback: "0.5"), Key("off", "Off", .number, fallback: "0.4"),
                    Key("count", "Count", .number, fallback: "3"), Key("stay", "Stay", .flag(true))]
        case "type":
            return [Key("at", "At", .time, required: true), Key("cps", "Per Second", .number, fallback: "20"), Key("dur", "Duration", .number)]
        default:
            return []
        }
    }

    /// The key that says when an act happens.
    public static func timeKey(_ act: String) -> String { act == "fly" ? "land" : "at" }

    /// The act as a menu and an edit name it: "Move".
    public static func title(_ act: String) -> String { act.prefix(1).uppercased() + act.dropFirst() }

    /// One act of a thing.
    public struct Row: Equatable {
        public let act: String
        /// Which of several moves, in file order; nil for an act written as one table.
        public let index: Int?
        /// How many moves the thing has, where the act is one of a list.
        public let count: Int
        /// Where the act's table is read: on the thing, or on its template.
        public let address: SceneFile.Address
        /// The template that gives it, where the thing itself does not write it.
        public let template: String?

        /// "move", or "move 2" where the thing has several.
        public var name: String { index.map { count > 1 ? "\(act) \($0 + 1)" : act } ?? act }
        /// What tells this row from the thing's others.
        public var id: String { act + (index.map { "#\($0)" } ?? "") }
    }

    /// Whether a thing takes a group's acts: a `[group.<name>]`, or a prop's use, which is a group the prop made.
    public static func isGroup(_ thing: SceneFile.Address, in file: SceneFile) -> Bool {
        thing.steps.first == .key("group") || file.value(at: thing + "prop") != nil
    }

    /// Where a key of the thing is read, and the template that gives it where the thing does not say it.
    static func source(_ key: String, of thing: SceneFile.Address, in file: SceneFile) -> (SceneFile.Address, String?)? {
        let own = thing + key
        if file.value(at: own) != nil { return (own, nil) }
        guard !isGroup(thing, in: file), let like = file.value(at: thing + "like") as? String else { return nil }
        let given = SceneFile.Address([.key("template"), .key(like), .key(key)])
        return file.value(at: given) != nil ? (given, like) : nil
    }

    /// The acts a thing has, in the engine's order, several moves in file order.
    public static func rows(of thing: SceneFile.Address, in file: SceneFile) -> [Row] {
        var rows: [Row] = []
        for act in isGroup(thing, in: file) ? groupNames : names {
            guard let (at, template) = source(act, of: thing, in: file) else { continue }
            if let list = file.value(at: at) as? [Any] {
                for i in list.indices {
                    rows.append(Row(act: act, index: i, count: list.count, address: SceneFile.Address(at.steps + [.index(i)]), template: template))
                }
            } else {
                rows.append(Row(act: act, index: nil, count: 1, address: at, template: template))
            }
        }
        return rows
    }

    /// A row's head: the act and its time as written ("fly · 0.18", "move 2 · sessions").
    public static func head(_ row: Row, in file: SceneFile) -> String {
        let time = FieldValue.text(file.value(at: row.address + timeKey(row.act)))
        return time.isEmpty ? row.name : row.name + " · " + time
    }

    /// The acts a thing may take and does not have: a move, unless its template gives its moves, since one written on
    /// the shape would be read into the template's and not after it; `fly` and `appear` only when it has neither,
    /// since the engine reads one and ignores the other; `tuck` only for a shape in no group, and only when the scene
    /// has cells; `type` only for a `text`.
    public static func addable(to thing: SceneFile.Address, in file: SceneFile, cells: [String]) -> [String] {
        let group = isGroup(thing, in: file)
        func has(_ act: String) -> Bool { source(act, of: thing, in: file) != nil }
        return (group ? groupNames : names).filter { act in
            switch act {
            case "move": return source(act, of: thing, in: file)?.1 == nil
            case "fly", "appear": return !has("fly") && !has("appear")
            case "tuck": return !has(act) && !cells.isEmpty && Placing.current(thing + "in", file) == nil
            case "type": return !has(act) && FieldValue.kind(of: thing, in: file) == "text"
            default: return !has(act)
            }
        }
    }

    /// The keys a new act starts with at a time: what it needs to read and nothing else, the time to two places.
    public static func starting(_ act: String, at time: Double, cells: [String]) -> [(String, Any)]? {
        let t = Placing.hundredths(max(time, 0))
        switch act {
        case "fly": return [("land", t), ("from", [-400, 0])]
        case "tuck":
            guard let cell = cells.sorted().first else { return nil }
            return [("cell", cell), ("at", t)]
        case "appear", "move", "exit", "blink", "type": return [("at", t)]
        default: return nil
        }
    }

    /// The edit that adds an act at a time, named "Add Move". A first act is written as an inline table on the thing;
    /// a second move makes the lone one the first of a list and goes after the last. `end` is given where the scene
    /// is a still (`end(for:)`): with an act its shapes must leave or the scene must end, so the same edit writes it
    /// where the file has none.
    public static func add(_ act: String, to thing: SceneFile.Address, at time: Double, cells: [String], end: Any? = nil) -> Edit {
        Edit("Add \(title(act))", needs: [thing]) { file in
            guard addable(to: thing, in: file, cells: cells).contains(act), let keys = starting(act, at: time, cells: cells) else {
                throw Placing.Refusal(message: "`\(thing)` cannot take a `\(act)` now")
            }
            if let end, file.value(at: "end") == nil { try file.set(end, at: "end") }
            let at = thing + act
            guard file.value(at: at) != nil else { return try file.set(keys, at: at) }
            try file.wrap(at: at)
            try file.insert(keys, at: (file.value(at: at) as? [Any])?.count ?? 0, in: at)
        }
    }

    /// The `end` an Add Act writes into this drawing's file where it has none: the still's length, or 4 seconds for
    /// one frame. Nil for a scene that moves already, whose length is its own.
    public static func end(for drawing: Drawing?) -> Any? {
        guard let drawing, drawing.isStill else { return nil }
        return Inserting.end(until: drawing.until, frames: drawing.frames)
    }

    /// The edit that takes an act away, named "Remove Move": its key, or its place in a list of several.
    public static func remove(_ row: Row, of thing: SceneFile.Address) -> Edit {
        Edit("Remove \(title(row.act))", needs: [thing]) { file in
            try own(row)
            guard file.value(at: row.address) != nil else { return }
            try file.remove(at: row.index != nil && row.count > 1 ? row.address : thing + row.act)
        }
    }

    static func own(_ row: Row) throws {
        if let template = row.template {
            throw Placing.Refusal(message: "The `\(row.act)` is from template `\(template)`: change it there, in the text")
        }
    }

    /// What a key's field shows: the text the file's value reads as, and empty where the file does not say it.
    public static func text(_ key: Key, of row: Row, in file: SceneFile) -> String {
        guard let value = file.value(at: row.address + key.name) else { return "" }
        if let list = value as? [Any] { return list.map { FieldValue.text($0) }.joined(separator: ", ") }
        return FieldValue.text(value)
    }

    /// Whether a flag is on: the file's word, or the engine's where it says none.
    public static func flag(_ key: Key, of row: Row, in file: SceneFile) -> Bool {
        if let said = file.value(at: row.address + key.name) as? Bool { return said }
        if case .flag(let d) = key.holds { return d }
        return false
    }

    /// What an empty field shows greyed: the engine's default, a style's `[motion]` duration included.
    public static func placeholder(_ key: Key, style: Style?) -> String {
        if let motion = key.motion {
            let m = (style ?? Style()).motion
            let x: Double
            switch motion {
            case .flight: x = m.flight
            case .tuck: x = m.tuck
            case .move: x = m.move
            case .spin: x = m.spin
            }
            return FieldValue.number(x, places: 3)
        }
        return key.fallback ?? ""
    }

    /// What typed text writes in a key, or nil for an empty field, which takes the key away.
    public static func value(_ typed: String, for key: Key) throws -> Any? {
        let s = typed.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return nil }
        func number(_ t: Substring) -> Any? {
            guard let x = Double(t), x.isFinite else { return nil }
            return x == x.rounded() && abs(x) < 1e15 ? Int(x) as Any : x as Any
        }
        func numbers() -> [Any]? {
            let parts = s.split(whereSeparator: { $0 == "," || $0 == " " }).map(number)
            return parts.contains { $0 == nil } ? nil : parts.map { $0! }
        }
        func refuse(_ what: String) -> Placing.Refusal { Placing.Refusal(message: "\(key.label) is \(what)") }
        switch key.holds {
        case .time, .word:
            return key.holds == .time ? (number(Substring(s)) ?? s) : s
        case .number:
            guard let x = number(Substring(s)) else { throw refuse("a number") }
            return x
        case .pair:
            guard let pair = numbers(), pair.count == 2 else { throw refuse("two numbers: x, y") }
            return pair
        case .size:
            guard let size = numbers(), (1...2).contains(size.count) else { throw refuse("a width, or a width and a height") }
            return size.count == 1 ? size[0] : size
        case .cell:
            return FieldValue.crop(s)
        case .flag:
            guard let on = ["true": true, "false": false][s] else { throw refuse("true or false") }
            return on
        }
    }

    /// One key of an act set from what was typed, named "Move To": an empty field takes an optional key away and
    /// leaves a required one as it is.
    public static func set(_ key: Key, to typed: String, in row: Row, of thing: SceneFile.Address) -> Edit {
        Edit("\(title(row.act)) \(key.label)", needs: [thing]) { file in
            try own(row)
            let at = row.address + key.name
            if let value = try value(typed, for: key) {
                try file.set(value, at: at)
            } else if !key.required, file.value(at: at) != nil {
                try file.remove(at: at)
            }
        }
    }

    /// A flag switched: written where it is not what the engine reads anyway, and taken away where it is.
    public static func set(_ key: Key, on: Bool, in row: Row, of thing: SceneFile.Address) -> Edit {
        Edit("\(title(row.act)) \(key.label)", needs: [thing]) { file in
            try own(row)
            let at = row.address + key.name
            if case .flag(let d) = key.holds, d == on {
                if file.value(at: at) != nil { try file.remove(at: at) }
            } else {
                try file.set(on, at: at)
            }
        }
    }
}
