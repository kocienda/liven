// What the inspector shows for a cast member's use, and for several things selected at once.
//
// A cast member's use shows the params its cast member declares: the names in the cast member file's `[params]`, each with the cast member's
// default, and the use's `with` value where it gives one. A cast member does not say what type a param is, so what is typed
// is written as a number when it reads as one and otherwise as a string.
//
// Several things show the fields they share: a field every one of them has, by key and control, and the numbers of
// Arrange that every one holds in the same kind of key. A value set is set on every one, as one edit.

import Foundation
import LivenKit

public enum Params {
    /// One name a cast member declares, with its default as a field's placeholder shows it.
    public struct Param: Equatable {
        public let name: String
        public let fallback: String

        public init(name: String, fallback: String) {
            self.name = name
            self.fallback = fallback
        }
    }

    /// The cast member a use is of, its own or its casting's (`like`); nil for a thing that is no cast member's use.
    public static func castMember(of use: SceneFile.Address, in file: SceneFile, drawing: Drawing? = nil) -> String? {
        file.value(at: use + "cast-member") as? String ?? Referring.casting(of: use, in: file, drawing: drawing)?.castMember
    }

    /// The name of the group a cast member's use makes, as the engine names it: its `id`, a shot's known as
    /// `<shot>/<id>`, else `<member>#<n>`, numbered among the uses of its member that write no `id` in entry order,
    /// the movie's own and then each shot's; nil for a thing that is no cast member's use, and for one whose name the
    /// file alone cannot say: a use with `each`, whose copies are groups of their own, or one numbered after such a use.
    public static func useName(of use: SceneFile.Address, in file: SceneFile, drawing: Drawing? = nil) -> String? {
        // The file is read in today's names, so a use written in an older name for `cast-member` is found too.
        func member(_ shape: [String: Any], _ entry: SceneFile.Address) -> String? {
            shape["cast-member"] as? String ?? castMember(of: entry, in: file, drawing: drawing)
        }
        let lists = ShapeList.all(in: Upgrading.values(of: file))
        guard let mine = lists.lazy.flatMap({ l in l.shapes.indices.map { (l.list.entry($0), l.shapes[$0]) } }).first(where: { $0.0 == use }),
              let name = member(mine.1, use) else { return nil }
        var n = 0
        for (list, shapes) in lists {
            for (i, shape) in shapes.enumerated() {
                let entry = list.entry(i)
                let id = shape["id"] as? String
                // A use with `each` makes a group per copy, each numbered or suffixed by a count the file may not say.
                if shape["each"] != nil, entry == use || (mine.1["id"] == nil && id == nil && member(shape, entry) == name) { return nil }
                if entry == use { return id.map { id in list.shot.map { "\($0)/\(id)" } ?? id } ?? "\(name)#\(n + 1)" }
                if id == nil, member(shape, entry) == name { n += 1 }
            }
        }
        return nil
    }

    /// A param's value at `t` where the sprite `use` moves it in time, by a formula, a go or a pose, as In Each Frame
    /// shows a value (`Framing.text`); nil for a param that does not move.
    public static func reading(_ name: String, of use: String, drawing: Drawing?, at t: Double) -> String? {
        guard let v = drawing?.paramReading(name, of: use, at: t), !v.isEmpty else { return nil }
        return Framing.text(v.count == 2 ? .point(v[0], v[1]) : .number(v[0]))
    }

    /// What a use's casting gives a param the use does not write, as its field's placeholder shows it; nil where
    /// the use writes it or no casting gives it.
    public static func cast(_ name: String, of use: SceneFile.Address, in file: SceneFile, drawing: Drawing?) -> String? {
        guard file.value(at: use + "with" + name) == nil, let casting = Referring.casting(of: use, in: file, drawing: drawing),
              let value = casting.with[name] else { return nil }
        return text(value)
    }

    /// The caption under a param a casting gives: "From maya", or "From maya in show.liven" for one a referred file
    /// gives; nil where the use writes the param or no casting gives it.
    public static func taken(_ name: String, of use: SceneFile.Address, in file: SceneFile, drawing: Drawing?, scene: URL?) -> String? {
        guard cast(name, of: use, in: file, drawing: drawing) != nil, let casting = Referring.casting(of: use, in: file, drawing: drawing) else { return nil }
        return "From \(casting.name)" + (casting.file.map { " in \(Referring.name(of: $0, scene: scene))" } ?? "")
    }

    /// Where a cast member's file is: in the cast members folder the caller gave, else `props/` beside the scene.
    public static func file(of castMember: String, sceneAt scene: URL, props: URL? = nil) -> URL {
        (props ?? scene.deletingLastPathComponent().appendingPathComponent("props")).appendingPathComponent(castMember + ".toml")
    }

    /// Where a use's cast member is read from, as the engine finds it: its file where there is one, and with none the file
    /// of the member of that name in the cast of the scene's style (`Cast.styleCast(of:styles:)`), read with `styles`
    /// the styles folder.
    public static func source(of castMember: String, sceneAt scene: URL, props: URL? = nil, styles: URL? = nil) -> URL {
        let own = file(of: castMember, sceneAt: scene, props: props)
        if !FileManager.default.fileExists(atPath: own.path), let member = Cast.styleCast(of: scene, styles: styles).file(named: castMember) { return member }
        return own
    }

    /// The cast member at `source` read, a member of a style's cast as any other file.
    public static func read(_ source: URL) throws -> SceneFile { try SceneFile(contentsOf: source) }

    /// The params a cast member file declares, by name.
    public static func declared(in castMember: SceneFile) -> [Param] {
        let params = (castMember.value(at: "params") as? [String: Any]) ?? [:]
        return params.keys.sorted().map { Param(name: $0, fallback: text(params[$0])) }
    }

    /// The roles a person's skin is chosen from, in the order a pop-up lists them; every style lays them under its own.
    public static let skins = ["skin", "skin-yellow", "skin-gray"]

    /// The colors a param is chosen from in a pop-up, or nil for a param that is not a color and is typed. A param is
    /// a color when its default is a role of `style`'s palette or a hex color. A skin param, named `skin` or with a
    /// skin role for its default, is chosen from the skins alone; any other color from the palette's roles less the
    /// skins and the `-dark` tones. Either pop-up also has Custom…, which writes any color as hex.
    public static func colors(for param: Param, in style: Style?) -> [String]? {
        guard let style else { return nil }
        let roles = ColorText.roles(in: style)
        let fallback = param.fallback
        guard ColorText.isHex(fallback) || roles.contains(fallback) else { return nil }
        if param.name == "skin" || skins.contains(fallback) { return skins.filter(roles.contains) }
        return roles.filter { !skins.contains($0) }
    }

    static func text(_ value: Any?) -> String {
        if let on = value as? Bool, value.map({ type(of: $0) == Bool.self }) == true { return on ? "true" : "false" }
        // A list param's sample, which no field could show whole, is said by its size.
        if let list = DataList.sample(value) {
            let n = list.count
            let word = list.kind == .rows ? "row" : list.kind == .words ? "word" : "point"
            return "\(n) \(word)\(n == 1 ? "" : "s")"
        }
        return FieldValue.text(value)
    }

    /// What a use gives a param, as its field shows it; empty where it gives none and the cast member's default holds.
    public static func text(_ name: String, of use: SceneFile.Address, in file: SceneFile) -> String {
        text(file.value(at: use + "with" + name))
    }

    /// What typed text writes: a number when it reads as one, otherwise the text; nothing when it is empty.
    public static func value(_ typed: String) -> Any? {
        let s = typed.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return nil }
        let digits = s.hasPrefix("-") ? s.dropFirst() : Substring(s)
        guard !digits.isEmpty, digits.allSatisfy({ $0 == "." || ($0.isASCII && $0.isNumber) }), let x = Double(s) else { return s }
        return x == x.rounded() && abs(x) < 1e15 ? Int(x) as Any : x as Any
    }

    /// One param set from what was typed, as one edit named for the param: written in the use's `with`, which is
    /// added where the use has none; emptied, the param goes, and a `with` left empty goes with it.
    public static func set(_ name: String, to typed: String, of use: SceneFile.Address) -> Edit {
        Edit(name.prefix(1).uppercased() + name.dropFirst(), needs: [use]) { file in
            let with = use + "with"
            if let value = value(typed) {
                if file.value(at: with) == nil { try file.set([(name, value)], at: with) }
                else { try file.set(value, at: with + name) }
            } else if file.value(at: with + name) != nil {
                try file.remove(at: with + name)
                if (file.value(at: with) as? [String: Any])?.isEmpty == true { try file.remove(at: with) }
            }
        }
    }
}

public enum Sharing {
    /// The fields every one of the things has, by key and control, in the first one's order; none where any of them
    /// is not a shape. A color and a paint are shared as a color, which both take.
    public static func fields(of things: [SceneFile.Address], in file: SceneFile) -> [ShapeField] {
        let each = things.map { thing -> [ShapeField] in
            guard Params.castMember(of: thing, in: file) == nil, let kind = FieldValue.kind(of: thing, in: file) else { return [] }
            return ShapeFields.of(kind)
        }
        guard let first = each.first else { return [] }
        let colors: [ShapeField.Control] = [.color, .paint]
        return first.compactMap { field in
            var control = field.control
            for fields in each.dropFirst() {
                guard let other = fields.first(where: { $0.key == field.key }) else { return nil }
                if other.control == control { continue }
                guard colors.contains(other.control), colors.contains(control) else { return nil }
                control = .color
            }
            return control == field.control ? field : ShapeField(field.key, field.label, control, fallback: field.fallback, required: field.required)
        }
    }

    /// What a key is across the things: the value they all have (nil where none says it), or `multiple` where they
    /// differ.
    public static func written(_ key: String, of things: [SceneFile.Address], in file: SceneFile) -> (value: Any?, multiple: Bool) {
        let values = things.map { FieldValue.written(key, of: $0, in: file) }
        guard let first = values.first else { return (nil, false) }
        let same = values.dropFirst().allSatisfy { v in
            switch (first, v) {
            case (nil, nil): return true
            case let (a?, b?): return "\(a)" == "\(b)" && type(of: a) == type(of: b)
            default: return false
            }
        }
        return same ? (first, false) : (nil, true)
    }

    /// One field set on every thing, as one edit named by the field's label; nil removes the key from each that has it.
    public static func set(_ field: ShapeField, to value: Any?, of things: [SceneFile.Address]) -> Edit {
        Edit(field.label, needs: things) { file in
            for thing in things { try FieldValue.set(field.key, named: field.label, to: value, of: thing).make(&file) }
        }
    }

    /// One number of Arrange across the things.
    public enum Shared: Equatable {
        /// Not every one of them holds it, or not in the same kind of key: it is not shown.
        case none
        /// They hold different numbers.
        case multiple
        case same(Double)
    }

    public struct Measures: Equatable {
        public var x = Shared.none, y = Shared.none, width = Shared.none, height = Shared.none, angle = Shared.none

        public init() {}
    }

    /// The numbers of Arrange the things share; nil while any of them is in motion or stands at the end of a move,
    /// when Arrange writes nothing for several at once.
    public static func measures(of things: [SceneFile.Address], in layout: SceneLayout, file: SceneFile) -> Measures? {
        var readings: [Measuring.Reading] = []
        for thing in things {
            guard let i = layout.index(of: thing), layout.isStill(i), let holders = layout.items[i].holders,
                  holders.place == .rest, holders.size == .rest, holders.tilt == .rest,
                  let r = Measuring.reading(of: thing, in: layout, file: file) else { return nil }
            readings.append(r)
        }
        guard let first = readings.first else { return nil }
        func shared(_ value: (Measuring.Reading) -> Double?) -> Shared {
            let values = readings.map(value)
            guard let a = values[0], !values.contains(where: { $0 == nil }) else { return .none }
            return values.allSatisfy { $0 == a } ? .same(a) : .multiple
        }
        var m = Measures()
        if readings.allSatisfy({ $0.placeKey == first.placeKey }) {
            m.x = shared { $0.x }
            m.y = shared { $0.y }
        }
        m.width = shared { r in
            switch r.size {
            case .pair(let w, _), .one(let w, _): return w
            default: return nil
            }
        }
        m.height = shared { r in
            if case .pair(_, let h) = r.size { return h }
            return nil
        }
        m.angle = shared { $0.angle }
        return m
    }

    /// One number of Arrange set on every thing, as one edit named as the gesture is.
    public static func set(_ measure: Measuring.Measure, to value: Double, of things: [SceneFile.Address], in layout: SceneLayout) -> Edit {
        Edit(measure.name, needs: things) { file in
            guard measures(of: things, in: layout, file: file) != nil else {
                throw Placing.Refusal(message: "One of them is in motion at this time, or stands at the end of a move. Move the playhead to where they all stand at rest.")
            }
            for thing in things { try Measuring.set(measure, to: value, of: thing, in: layout).make(&file) }
        }
    }
}
