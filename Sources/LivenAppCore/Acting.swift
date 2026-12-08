// The acts a shape or a group has, as the inspector shows and changes them. Each act's keys, with the default the
// engine gives a key the file does not say, are one table here, written after `Scene.init`, which reads them. An act
// is a row: its name and its time as written. A new act is written with the keys it needs to read and nothing else,
// at the playhead to two places, as an inline table on the thing; a second move wraps the lone one as the first of a
// list and goes after it. An act the thing's template gives is shown and not changed. A named move's use (`enter`,
// `leave`, an entry of `accent`) is a row too, among the acts it stands for, whose fields are the move, its time,
// length and curve and its params; a use written as the move's name alone becomes a table when a field is set.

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
        /// One number or two: a move's `size`, and a `scale`, where two scale each axis alone.
        case size
        /// On or off, with what the engine reads when the file does not say.
        case flag(Bool)
        /// A cell: a name in the bindings' cells, or four numbers.
        case cell
        /// A word.
        case word
        /// A curve: a name, four numbers of a bezier, or `spring` and its bounce.
        case ease
        /// One of a list of words: a pop-up of them.
        case choice([String])
        /// Path data, or the `id` of a `path` to travel along: a field that lists the scene's paths.
        case track
        /// A color: a palette role or `#rrggbb`, chosen from the style's palette.
        case color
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
    public static let names = ["fly", "appear", "move", "accent", "draw", "tuck", "exit", "blink", "type"]
    /// The acts a group takes.
    public static let groupNames = ["fly", "appear", "move", "accent", "exit", "blink"]

    /// An act's keys in the order the inspector shows them; a group's move takes no `stagger`, `size`, `morph`, `d` or
    /// paint, and a group's accent no `stagger` or `color`.
    public static func keys(of act: String, group: Bool = false) -> [Key] {
        switch act {
        case "fly":
            return [Key("land", "Land", .time, required: true), Key("from", "From", .pair), Key("from_at", "From At", .pair),
                    Key("flight", "Flight", .number, motion: .flight), Key("spin", "Spin", .number, motion: .spin),
                    Key("scale", "Scale", .size, fallback: "1"), Key("fade", "Fade", .number, fallback: "0"), Key("ease", "Ease", .ease, fallback: "out-cubic")]
        case "appear":
            return [Key("at", "At", .time, required: true), Key("dur", "Duration", .number, motion: .move), Key("scale", "Scale", .size, fallback: "0.72"), Key("spin", "Spin", .number, fallback: "0"), Key("ease", "Ease", .ease, fallback: "out-cubic")]
        case "move":
            let all = [Key("at", "At", .time, required: true), Key("stagger", "Stagger", .number, fallback: "0"), Key("dur", "Duration", .number, motion: .move),
                       Key("to", "To", .pair), Key("size", "Size", .size), Key("scale", "Scale", .size), Key("tilt", "Tilt", .number, fallback: "0"), Key("skew", "Skew", .pair),
                       Key("opacity", "Opacity", .number), Key("color", "Color", .color), Key("stroke", "Stroke", .color), Key("stroke_width", "Stroke Width", .number),
                       Key("morph", "Morph", .flag(false)), Key("fade", "Fade", .number), Key("gone", "Gone", .flag(false)), Key("arc", "Arc", .number, fallback: "0"), Key("ease", "Ease", .ease, fallback: "in-out-cubic"),
                       Key("d", "Path Data", .word), Key("along", "Along", .track), Key("orient", "Orient", .flag(false))]
            return group ? all.filter { !["stagger", "size", "morph", "d", "color", "stroke", "stroke_width"].contains($0.name) } : all
        case "accent":
            let all = [Key("at", "At", .time, required: true), Key("stagger", "Stagger", .number, fallback: "0"), Key("dur", "Duration", .number, motion: .move),
                       Key("scale", "Scale", .size, fallback: "1"), Key("by", "By", .pair, fallback: "0, 0"), Key("tilt", "Tilt", .number, fallback: "0"),
                       Key("fade", "Fade", .number, fallback: "0"), Key("color", "Color", .color), Key("wave", "Wave", .word, fallback: "bump or swing"), Key("count", "Count", .number, fallback: "1"),
                       Key("decay", "Decay", .flag(false))]
            return group ? all.filter { $0.name != "stagger" && $0.name != "color" } : all
        case "draw":
            return [Key("at", "At", .time, required: true), Key("stagger", "Stagger", .number, fallback: "0"), Key("dur", "Duration", .number, motion: .move),
                    Key("from", "From", .number, fallback: "0"), Key("to", "To", .number, fallback: "1"), Key("ease", "Ease", .ease, fallback: "in-out-cubic")]
        case "tuck":
            return [Key("cell", "Cell", .cell, required: true), Key("at", "At", .time, fallback: "snap"), Key("stagger", "Stagger", .number, fallback: "0"),
                    Key("dur", "Duration", .number, motion: .tuck), Key("fit", "Fit", .word, fallback: "rect, width or box"), Key("light", "Light", .flag(false)), Key("ease", "Ease", .ease, fallback: "in-out-cubic")]
        case "exit":
            return [Key("at", "At", .time, required: true), Key("dur", "Duration", .number, motion: .flight), Key("by", "By", .pair, fallback: "0, 0"), Key("fade", "Fade", .flag(true)), Key("scale", "Scale", .size, fallback: "1"), Key("spin", "Spin", .number, fallback: "0"), Key("ease", "Ease", .ease, fallback: "in-cubic")]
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
        /// Which of several moves or accents, in file order; nil for an act written as one table.
        public let index: Int?
        /// How many moves or accents the thing has, where the act is one of a list.
        public let count: Int
        /// Where the act's table is read: on the thing, or on its template.
        public let address: SceneFile.Address
        /// The template that gives it, where the thing itself does not write it.
        public let template: String?
        /// The named move a use is of (`enter = "pop"`); nil for an act the file writes out.
        public var move: String? = nil

        /// "move", or "move 2" where the thing has several; a named move's use is its move's name.
        public var name: String { move ?? index.map { count > 1 ? "\(act) \($0 + 1)" : act } ?? act }
        /// What tells this row from the thing's others.
        public var id: String { act + (index.map { "#\($0)" } ?? "") }
    }

    /// Whether a thing takes a group's acts: a `[group.<name>]`, or a cast member's use, which is a group the cast member made.
    public static func isGroup(_ thing: SceneFile.Address, in file: SceneFile) -> Bool {
        ShapeList.isGroup(thing) || file.value(at: thing + "cast-member") != nil
    }

    /// Where a key of the thing is read, and the template that gives it where the thing does not say it.
    static func source(_ key: String, of thing: SceneFile.Address, in file: SceneFile) -> (SceneFile.Address, String?)? {
        let own = thing + key
        if file.value(at: own) != nil { return (own, nil) }
        guard !isGroup(thing, in: file), let like = file.value(at: thing + "like") as? String else { return nil }
        let given = SceneFile.Address([.key("template"), .key(like), .key(key)])
        return file.value(at: given) != nil ? (given, like) : nil
    }

    /// The keys rows are listed by: the acts in the engine's order, `enter` with the arrivals, `travel` with the
    /// moves and `leave` with the exits. `accent` holds raw accents and named ones alike.
    static func order(group: Bool) -> [String] {
        (group ? groupNames : names).flatMap { act -> [String] in
            act == "appear" ? ["appear", "enter"] : act == "move" ? ["move", "travel"] : act == "exit" ? ["exit", "leave"] : [act]
        }
    }

    /// The move a use names: `"pop"`, or `{ move = "pop", … }`; nil for a raw act.
    static func moveName(_ value: Any?) -> String? {
        (value as? String) ?? (value as? [String: Any])?["move"] as? String
    }

    /// The acts a thing has, in the engine's order, several moves or accents in file order, a named move's use among
    /// the acts it becomes.
    public static func rows(of thing: SceneFile.Address, in file: SceneFile) -> [Row] {
        var rows: [Row] = []
        for act in order(group: isGroup(thing, in: file)) {
            guard let (at, template) = source(act, of: thing, in: file) else { continue }
            let value = file.value(at: at)
            if act == "enter" || act == "leave" {
                if let move = moveName(value) { rows.append(Row(act: act, index: nil, count: 1, address: at, template: template, move: move)) }
                continue
            }
            func named(_ v: Any?) -> String? { act == "accent" || act == "travel" ? moveName(v) : nil }
            // A `travel` is a named move's use, one or a list; on a use that rides a route it is a number, and no act.
            if act == "travel", !((value as? [Any]) ?? [value as Any]).contains(where: { moveName($0) != nil }) { continue }
            if let list = value as? [Any] {
                for i in list.indices {
                    rows.append(Row(act: act, index: i, count: list.count, address: SceneFile.Address(at.steps + [.index(i)]), template: template, move: named(list[i])))
                }
            } else {
                rows.append(Row(act: act, index: nil, count: 1, address: at, template: template, move: named(value)))
            }
        }
        return rows
    }

    /// A named move's use's keys in the order the inspector shows them: the move, a pop-up of the moves of its role;
    /// its time, length and curve, each falling back on the move's own; and one field per param, a choice a pop-up
    /// of its options, each falling back on the move's default.
    public static func keys(forMove move: Move, catalog: MotionCatalog) -> [Key] {
        let peers = catalog.moves.compactMap(\.move).filter { $0.role == move.role }.map(\.name)
        var keys = [Key("move", "Move", .choice(peers), required: true),
                    Key("at", "At", .time, fallback: move.role == .leave ? "snap" : "0")]
        // A trip's end, which every use of a move to travel by gives.
        if move.role == .travel { keys.append(Key("to", "To", .pair, required: true)) }
        keys += [Key("dur", "Duration", .number, fallback: FieldValue.number(move.dur, places: 3)),
                    Key("ease", "Ease", .ease, fallback: move.curveName)]
        for name in move.params.keys.sorted() {
            let given = move.params[name]
            let fallback = given.map { FieldValue.text($0) }
            if let options = move.choices[name] {
                keys.append(Key(name, title(name), .choice(options.keys.sorted()), fallback: fallback))
            } else {
                keys.append(Key(name, title(name), given is String ? .word : .number, fallback: fallback))
            }
        }
        return keys
    }

    /// A use written as the move's name alone (`enter = "pop"`) written as a table (`{ move = "pop" }`), so a key
    /// can be set in it.
    static func tabled(_ row: Row, in file: inout SceneFile) throws {
        guard let move = row.move, file.value(at: row.address) is String else { return }
        try file.set([("move", move)] as [(String, Any)], at: row.address)
    }

    /// The edit that makes a named move's use another move, named "Enter Move": its time, length and curve kept, and
    /// the params the new move does not take dropped. A use written as a name stays a name.
    public static func setMove(to name: String, in row: Row, of thing: SceneFile.Address, catalog: MotionCatalog) -> Edit {
        Edit("\(title(row.act)) Move", needs: [thing]) { file in
            try own(row)
            guard let old = row.move else { throw Placing.Refusal(message: "The `\(row.act)` is no named move") }
            guard let new = try catalog.move(named: name) else { throw Placing.Refusal(message: "There is no move `\(name)`") }
            if let was = try catalog.move(named: old), was.role != new.role {
                throw Placing.Refusal(message: "`\(name)` is a move to \(new.role.rawValue), and this one is to \(was.role.rawValue)")
            }
            guard let table = file.value(at: row.address) as? [String: Any] else { return try file.set(name, at: row.address) }
            let kept = Set(["move", "at", "to", "dur", "ease"]).union(new.params.keys)
            for key in table.keys.sorted() where !kept.contains(key) { try file.remove(at: row.address + key) }
            try file.set(name, at: row.address + "move")
        }
    }

    /// A row's head: the act and its time as written ("fly · 0.18", "move 2 · sessions").
    public static func head(_ row: Row, in file: SceneFile) -> String {
        let time = FieldValue.text(file.value(at: row.address + timeKey(row.act)))
        return time.isEmpty ? row.name : row.name + " · " + time
    }

    /// The acts a thing may take and does not have: a move or an accent, unless its template gives them, since one written on
    /// the shape would be read into the template's and not after it; `fly` and `appear` only when it has neither,
    /// since the engine reads one and ignores the other; `tuck` only for a shape in no group, and only when the scene
    /// has cells; `type` only for a `text`; `draw` only for a shape with an outline, a `path`, a `rect` or a `disc`, and
    /// on a shape only, since a group has no stroke. Of named moves: `enter` with no `fly`, `appear` or `enter`, `leave` with no
    /// `exit` or `leave`, an accent's moves wherever a raw accent may go, and `travel` wherever a raw move may,
    /// but on a use that rides a route, whose `travel` is how far along it stands.
    public static func addable(to thing: SceneFile.Address, in file: SceneFile, cells: [String]) -> [String] {
        let group = isGroup(thing, in: file)
        func has(_ act: String) -> Bool { source(act, of: thing, in: file) != nil }
        return order(group: group).filter { act in
            switch act {
            case "move", "accent": return source(act, of: thing, in: file)?.1 == nil
            case "travel":
                return source(act, of: thing, in: file)?.1 == nil && source("move", of: thing, in: file)?.1 == nil
                    && file.value(at: thing + "route") == nil && Placing.number(file.value(at: thing + "travel")) == nil
            case "fly", "appear": return !has("fly") && !has("appear") && Placing.current(thing + "enter", file) == nil
            case "enter": return !has("fly") && !has("appear") && !has("enter")
            case "exit": return !has(act) && Placing.current(thing + "leave", file) == nil
            case "leave": return !has("exit") && !has("leave")
            case "tuck": return !has(act) && !cells.isEmpty && Placing.current(thing + "in", file) == nil
            case "type": return !has(act) && FieldValue.kind(of: thing, in: file) == "text"
            case "draw": return source(act, of: thing, in: file)?.1 == nil && Acting.outlined.contains(FieldValue.kind(of: thing, in: file) ?? "")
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
        case "accent": return [("at", t), ("scale", 1.1)]
        case "appear", "move", "draw", "exit", "blink", "type": return [("at", t)]
        default: return nil
        }
    }

    /// The edit that adds an act at a time, named "Add Move". A first act is written as an inline table on the thing;
    /// a second move or accent makes the lone one the first of a list and goes after the last. `end` is given where the scene
    /// is a still (`end(for:)`): with an act its shapes must leave or the scene must end, so the same edit writes it
    /// where the file has none.
    public static func add(_ act: String, to thing: SceneFile.Address, at time: Double, cells: [String], end: Any? = nil) -> Edit {
        Edit("Add \(title(act))", needs: [thing]) { file in
            guard addable(to: thing, in: file, cells: cells).contains(act), let keys = starting(act, at: time, cells: cells) else {
                throw Placing.Refusal(message: "`\(thing)` cannot take a `\(act)` now")
            }
            if let end, file.value(at: "end") == nil { try file.set(end, at: "end") }
            if act == "draw", !stroked(thing, in: file) { try file.set("ink", at: thing + "stroke") }
            try written(keys, as: act, on: thing, in: &file)
        }
    }

    /// The kinds with an outline a `draw` reveals.
    public static let outlined = ["path", "rect", "disc", "text", "line", "limb", "arc", "polygon", "star"]

    /// Whether a shape has a stroke for a `draw` to trim: one it says, its template's, or the `ink` the engine strokes a
    /// shape in when it has no fill, a `path` with no `color` or any of the three with `fill = false`. A `draw` added to a
    /// shape with none writes `stroke = "ink"` with it, since the engine refuses a draw with nothing to draw. A `text`
    /// needs none: a draw writes its letters on with a pen of its own.
    static func stroked(_ thing: SceneFile.Address, in file: SceneFile) -> Bool {
        if FieldValue.kind(of: thing, in: file) == "text" { return true }
        if Placing.current(thing + "stroke", file) != nil { return true }
        if Placing.current(thing + "fill", file) as? Bool == false { return true }
        return ["path", "line", "arc"].contains(FieldValue.kind(of: thing, in: file) ?? "") && Placing.current(thing + "color", file) == nil
    }

    /// A new act's keys written on the thing: an inline table, or after the last of a list where it has one already.
    private static func written(_ keys: [(String, Any)], as act: String, on thing: SceneFile.Address, in file: inout SceneFile) throws {
        let at = thing + act
        guard file.value(at: at) != nil else { return try file.set(keys, at: at) }
        try file.wrap(at: at)
        try file.insert(keys, at: (file.value(at: at) as? [Any])?.count ?? 0, in: at)
    }

    /// The edit that adds a named move's use at a time, named "Add Pop": `enter = { move = "pop", at = 1.23 }`, an
    /// accent's or a trip's after the thing's others as `add` writes one. A trip is written with where it ends,
    /// `Acting.trip` to the right of where the thing is written, which the To field then sets.
    public static func addMove(_ name: String, role: Move.Role, to thing: SceneFile.Address, at time: Double, cells: [String] = [], end: Any? = nil) -> Edit {
        Edit("Add \(title(name))", needs: [thing]) { file in
            let key = role.rawValue
            guard addable(to: thing, in: file, cells: cells).contains(key) else {
                throw Placing.Refusal(message: "`\(thing)` cannot take a move to \(key) now")
            }
            if let end, file.value(at: "end") == nil { try file.set(end, at: "end") }
            var keys: [(String, Any)] = [("move", name), ("at", Placing.hundredths(max(time, 0)))]
            if role == .travel {
                let at = ((Placing.current(thing + "at", file) as? [Any]) ?? []).compactMap(Placing.number)
                let from = at.count == 2 ? at : [0, 0]
                keys.append(("to", [Placing.hundredths(from[0] + trip), Placing.hundredths(from[1])]))
            }
            try written(keys, as: key, on: thing, in: &file)
        }
    }

    /// How far to the right of where a thing is written a new trip ends, px.
    public static let trip = 300.0

    /// One role's moves as Add Act offers them: the key that uses them, its title, and the moves by way.
    public struct MoveMenu: Equatable {
        public struct Way: Equatable {
            /// "In place"; "Other" for moves whose files say no way.
            public let heading: String
            public let moves: [String]

            public init(heading: String, moves: [String]) {
                self.heading = heading
                self.moves = moves
            }
        }
        public let key: String
        public let title: String
        public let ways: [Way]
    }

    /// The roles Add Act lists moves under, with their titles.
    public static let moveRoles: [(role: Move.Role, title: String)] = [(.enter, "Enter"), (.leave, "Leave"), (.travel, "Travel"), (.accent, "Emphasis")]

    /// The submenus of moves Add Act offers a thing that may take `addable`: one a role it may take and the catalog
    /// has a move for, its moves by way in the grid's order, each way's in the catalog's.
    public static func moveMenus(_ moves: [Move], addable: [String]) -> [MoveMenu] {
        moveRoles.compactMap { role, title in
            guard addable.contains(role.rawValue) else { return nil }
            let ways = (Move.Way.allCases.map(Optional.some) + [nil]).compactMap { way -> MoveMenu.Way? in
                let under = moves.filter { $0.role == role && $0.way == way }.map(\.name)
                return under.isEmpty ? nil : MoveMenu.Way(heading: way?.heading ?? "Other", moves: under)
            }
            return ways.isEmpty ? nil : MoveMenu(key: role.rawValue, title: title, ways: ways)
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
        if key.name == "move", let move = row.move { return move }
        guard let value = file.value(at: row.address + key.name) else { return "" }
        if let spring = (value as? [String: Any])?["spring"] as? [String: Any] {
            return ["spring", spring["bounce"].map { FieldValue.text($0) }].compactMap { $0 }.joined(separator: " ")
        }
        if let list = value as? [Any] { return list.map { FieldValue.text($0) }.joined(separator: ", ") }
        return FieldValue.text(value)
    }

    /// Whether a flag is on: the file's word, or the engine's where it says none.
    public static func flag(_ key: Key, of row: Row, in file: SceneFile) -> Bool {
        if let said = file.value(at: row.address + key.name) as? Bool { return said }
        if case .flag(let d) = key.holds { return d }
        return false
    }

    /// What an empty field shows grayed: the engine's default, a style's `[motion]` duration included.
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
        // A formula is written as text, read for its grammar alone: whole, or one element of a pair.
        switch key.holds {
        case .time, .number, .pair, .size:
            let pairs = key.holds == .pair || key.holds == .size
            if s.hasPrefix("="), !pairs || !s.contains(",") { return try FieldValue.typedExpression(s).get() }
            if s.hasPrefix("="), case .success(let whole) = FieldValue.typedExpression(s) { return whole }
            if pairs, s.contains("=") {
                let parts = s.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                guard (key.holds == .pair ? 2...2 : 1...2).contains(parts.count) else { throw refuse("two values: x, y") }
                return try parts.map { try FieldValue.typedExpression($0).get() }
            }
        default: break
        }
        switch key.holds {
        case .time, .word, .track, .color:
            return key.holds == .time ? (number(Substring(s)) ?? s) : s
        case .choice(let options):
            guard options.contains(s) else { throw refuse("one of " + options.joined(separator: ", ")) }
            return s
        case .number:
            guard let x = number(Substring(s)) else { throw refuse("a number") }
            return x
        case .pair:
            guard let pair = numbers(), pair.count == 2 else { throw refuse("two numbers: x, y") }
            return pair
        case .size:
            guard let size = numbers(), (1...2).contains(size.count) else { throw refuse(key.name == "scale" ? "one number, or two: x, y" : "a width, or a width and a height") }
            return size.count == 1 ? size[0] : size
        case .cell:
            return FieldValue.crop(s)
        case .flag:
            guard let on = ["true": true, "false": false][s] else { throw refuse("true or false") }
            return on
        case .ease:
            // `spring 0.3` is the spring of that bounce; four numbers are a bezier; anything else is a curve's name.
            let words = s.split(separator: " ")
            var written: Any = s
            if words.first == "spring", words.count == 2 {
                guard let b = number(words[1]) else { throw refuse("a curve: spring and a bounce from 0 to 0.9") }
                written = ["spring": ["bounce": b]]
            } else if let four = numbers(), four.count == 4 {
                written = four
            }
            do {
                _ = try Curve.read(written, at: key.name)
            } catch {
                throw Placing.Refusal(message: "\(error)")
            }
            return written
        }
    }

    /// One key of an act set from what was typed, named "Move To": an empty field takes an optional key away and
    /// leaves a required one as it is.
    public static func set(_ key: Key, to typed: String, in row: Row, of thing: SceneFile.Address) -> Edit {
        Edit("\(title(row.act)) \(key.label)", needs: [thing]) { file in
            try own(row)
            let at = row.address + key.name
            let value = try value(typed, for: key)
            if value != nil || file.value(at: at) != nil { try tabled(row, in: &file) }
            if let value {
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
            try tabled(row, in: &file)
            if case .flag(let d) = key.holds, d == on {
                if file.value(at: at) != nil { try file.remove(at: at) }
            } else {
                try file.set(on, at: at)
            }
        }
    }
}
