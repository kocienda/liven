// What the inspector's Style pop-up and Style section show and write. Choosing a style writes `style.name`. Editing a
// look writes the scene's own `[style]` overrides, one key an edit, and never the style file, so no control here can
// change another scene. A value the scene overrides is one its `[style]` writes; a section's Reset and Revert to
// Style remove those keys. Save as New Style writes the look as it is drawn to a file that stands alone, every key
// of all five tables, and then, as one edit, names it in the scene and removes the overrides it now holds.

import AppKit
import LivenKit

/// One of a style's five tables.
public enum StyleSection: String, CaseIterable {
    case ground, palette, shadow, motion, type

    /// As the Style section heads it.
    public var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

/// One key of a style, as the Style section shows it. The palette's roles are not listed here: they are the style's own.
public struct StyleField: Equatable {
    public enum Control: Equatable {
        /// Six hex digits in a color well.
        case color
        /// A color the style may leave out: emptied, the scene's key is removed.
        case optionalColor
        /// One of these words.
        case choice([String])
        /// A number in a field with a stepper, held to the range.
        case number(ClosedRange<Double>, step: Double, places: Int)
        /// A face, by its PostScript name.
        case font
    }

    public let section: StyleSection
    public let key: String
    public let label: String
    public let control: Control

    /// The edit's name, as Undo shows it: "Shadow Blur".
    public var name: String { "\(section.title) \(label)" }
}

/// A style the Style pop-up offers.
public struct StyleChoice: Equatable {
    /// What the scene writes as `style.name`.
    public let name: String
    /// What the pop-up shows: the name, or `tug · built-in` for the look no file holds.
    public let title: String
    /// The file it is read from; nil for the built-in look.
    public let file: URL?

    public init(name: String, title: String, file: URL?) {
        self.name = name
        self.title = title
        self.file = file
    }
}

/// A role of the palette as the Style section rows it: its color, and its `-dark` tone where the palette has one.
public struct PaletteRow: Equatable {
    public let role: String
    public let hex: String
    public let dark: String?

    public init(role: String, hex: String, dark: String?) {
        self.role = role
        self.hex = hex
        self.dark = dark
    }
}

public enum Styling {
    // MARK: The fields

    static let seconds = StyleField.Control.number(0.01...30, step: 0.05, places: 2)

    /// Every key of a style but the palette's roles, in the order the Style section shows them. The ranges keep a value
    /// the engine can draw with: a pitch of 0 would never finish a grid, and a duration of 0 divides by it.
    public static let fields: [StyleField] = [
        StyleField(section: .ground, key: "use", label: "Ground", control: .choice(["first", "second"])),
        StyleField(section: .ground, key: "color", label: "Color", control: .color),
        StyleField(section: .ground, key: "to", label: "Gradient To", control: .optionalColor),
        StyleField(section: .ground, key: "pattern", label: "Pattern", control: .choice(["grid", "dots", "plain", "none"])),
        StyleField(section: .ground, key: "pitch", label: "Pitch", control: .number(4...2000, step: 1, places: 0)),
        StyleField(section: .ground, key: "line", label: "Line", control: .color),
        StyleField(section: .ground, key: "line_alpha", label: "Line Alpha", control: .number(0...1, step: 0.05, places: 2)),
        StyleField(section: .ground, key: "line_width", label: "Line Width", control: .number(0...40, step: 0.5, places: 1)),
        StyleField(section: .shadow, key: "dx", label: "Across", control: .number(-400...400, step: 1, places: 0)),
        StyleField(section: .shadow, key: "dy", label: "Offset", control: .number(-400...400, step: 1, places: 0)),
        StyleField(section: .shadow, key: "blur", label: "Blur", control: .number(0...400, step: 1, places: 0)),
        StyleField(section: .shadow, key: "alpha", label: "Alpha", control: .number(0...1, step: 0.05, places: 2)),
        StyleField(section: .motion, key: "flight", label: "Flight", control: seconds),
        StyleField(section: .motion, key: "tuck", label: "Tuck", control: seconds),
        StyleField(section: .motion, key: "clear", label: "Clear", control: seconds),
        StyleField(section: .motion, key: "move", label: "Move", control: seconds),
        StyleField(section: .motion, key: "spin", label: "Spin", control: .number(-20...20, step: 0.5, places: 1)),
        StyleField(section: .motion, key: "jaunt", label: "Jaunt", control: .number(0...2, step: 0.05, places: 2)),
        StyleField(section: .type, key: "font", label: "Font", control: .font),
    ]

    public static func fields(of section: StyleSection) -> [StyleField] { fields.filter { $0.section == section } }

    public static func field(_ section: StyleSection, _ key: String) -> StyleField? {
        fields.first { $0.section == section && $0.key == key }
    }

    /// What a field holds in the look the scene is drawn in: a `Double` or a `String`, and nil for a second ground
    /// color the look does not have.
    public static func value(_ field: StyleField, in style: Style) -> Any? {
        switch (field.section, field.key) {
        case (.ground, "color"): return style.ground.color
        case (.ground, "use"): return style.ground.use
        case (.ground, "to"): return style.ground.to
        case (.ground, "pattern"): return style.ground.pattern
        case (.ground, "pitch"): return style.ground.pitch
        case (.ground, "line"): return style.ground.line
        case (.ground, "line_alpha"): return style.ground.lineAlpha
        case (.ground, "line_width"): return style.ground.lineWidth
        case (.shadow, "dx"): return style.shadow.dx
        case (.shadow, "dy"): return style.shadow.dy
        case (.shadow, "blur"): return style.shadow.blur
        case (.shadow, "alpha"): return style.shadow.alpha
        case (.motion, "flight"): return style.motion.flight
        case (.motion, "tuck"): return style.motion.tuck
        case (.motion, "clear"): return style.motion.clear
        case (.motion, "move"): return style.motion.move
        case (.motion, "spin"): return style.motion.spin
        case (.motion, "jaunt"): return style.motion.jaunt
        case (.type, "font"): return style.font
        default: return nil
        }
    }

    // MARK: Choosing a style

    /// The looks the pop-up offers as built in: Neomod's one, `neomod`, and `tug`, the engine's fallback, only to a
    /// scene that names it or is drawn in it (`current`). A former name, such as `carved`, is never offered, and nor
    /// is `liven`, the old look, which is carried but withheld (`Style.withheld`); a scene that names either still
    /// loads and keeps its name until another is chosen. Tooled, retired to a preset, is offered as any look of the
    /// library's styles folder is, once the preset is installed.
    public static func builtIn(current: String? = nil) -> [String] {
        Style.builtIn.filter { $0 != "tug" || $0 == current }
    }

    /// The styles the pop-up offers: every `<name>.toml` of the styles folder that reads as a style, by name, then
    /// each look of every style folder in it (`ink`, `ink-night`) a flat file has not already offered, and first the
    /// looks built into the engine that it offers (`builtIn(current:)`), each where the folder has no look of its
    /// name or there is no folder. `current` is the style the scene names or is drawn in.
    public static func choices(in folder: URL?, current: String? = nil) -> [StyleChoice] {
        var found: [StyleChoice] = []
        if let folder, let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) {
            for file in names.sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) where file.hasSuffix(".toml") {
                let name = String(file.dropLast(5))
                guard !name.isEmpty, (try? Style.load(name: name, dir: folder, overrides: [:])) != nil else { continue }
                found.append(StyleChoice(name: name, title: name, file: folder.appendingPathComponent(file)))
            }
        }
        for styleFolder in StyleFolder.folders(in: folder) {
            for look in styleFolder.looks where !found.contains(where: { $0.name == look }) {
                guard let file = styleFolder.file(ofLook: look), (try? Style.load(name: look, dir: folder, overrides: [:])) != nil else { continue }
                found.append(StyleChoice(name: look, title: look, file: file))
            }
        }
        let builtIn = builtIn(current: current).filter { name in !found.contains { $0.name == name } }
        found.insert(contentsOf: builtIn.map { StyleChoice(name: $0, title: "\($0) · built-in", file: nil) }, at: 0)
        return found
    }

    /// The style the scene names: `style.name`, or `tug` where it names none.
    public static func current(in file: SceneFile, drawing: Drawing? = nil) -> String {
        if let own = file.value(at: "style.name") as? String { return own }
        // A style a referred file gives is the one the scene is drawn in.
        if let drawing, drawing.env.referral?.given["style.name"] != nil { return drawing.env.style.name }
        return "tug"
    }

    /// Choosing a style: `style.name`, and nothing where the scene is drawn in that one already. A style the scene
    /// takes from a referred file (`taken`) is written as its own whatever it is, so the choice holds.
    public static func choose(_ name: String, taken: Bool = false) -> Edit {
        Edit("Style") { file in
            if taken || current(in: file) != name { try file.set(name, at: "style.name") }
        }
    }

    // MARK: Day and night

    /// A style and its twin, each by the name the scene would write, with which of the two is the day: the one whose
    /// ground is lighter, and the scene's own where the two are as light.
    public struct Twins: Equatable {
        /// The style the scene names now.
        public var current: String
        /// The other half, as the scene would name it.
        public var twin: String
        /// Whether the scene's style is the day of the two.
        public var currentIsDay: Bool
        public var day: String { currentIsDay ? current : twin }
        public var night: String { currentIsDay ? twin : current }

        public init(current: String, twin: String, currentIsDay: Bool) {
            self.current = current; self.twin = twin; self.currentIsDay = currentIsDay
        }
    }

    /// The scene's style and its twin, where the style names a twin that can be found: among the built-in looks, in
    /// the folder of the style's own file, or in the styles folder. Nil for a style with no twin, and for a twin
    /// found nowhere.
    public static func twins(in file: SceneFile, styles: URL?) -> Twins? {
        let folder = file.url?.deletingLastPathComponent()
        guard let base = base(of: file, styles: styles), let twin = base.twin else { return nil }
        // Beside the style's own file first, so a pair kept together outside the styles folder finds each other.
        var places: [URL?] = []
        if let own = base.file?.deletingLastPathComponent() { places.append(own) }
        places.append(styles)
        for dir in places {
            guard let found = try? Style.load(name: twin, dir: dir, overrides: [:], folder: folder) else { continue }
            let name: String
            if let path = found.file, let scene = file.url {
                name = reference(to: path, from: scene, styles: styles)
            } else {
                name = twin
            }
            let day = Style.lightness(base.ground.color) >= Style.lightness(found.ground.color)
            return Twins(current: current(in: file), twin: name, currentIsDay: day)
        }
        return nil
    }

    /// The switch to the twin: `style.name` alone, the scene's own `[style]` overrides kept. Nil where the style has
    /// no twin to switch to.
    public static func switchToTwin(in file: SceneFile, styles: URL?) -> Edit? {
        guard let pair = twins(in: file, styles: styles) else { return nil }
        return Edit(pair.currentIsDay ? "Switch to Night" : "Switch to Day") { file in
            try file.set(pair.twin, at: "style.name")
        }
    }

    /// The switch to one half of the pair, by `day`: nothing where the scene is in that half already.
    public static func switchTo(day: Bool, in file: SceneFile, styles: URL?) -> Edit? {
        guard let pair = twins(in: file, styles: styles), pair.currentIsDay != day else { return nil }
        return switchToTwin(in: file, styles: styles)
    }

    // MARK: What the scene overrides

    static func address(_ section: StyleSection, _ key: String? = nil) -> SceneFile.Address {
        SceneFile.Address([.key("style"), .key(section.rawValue)] + (key.map { [.key($0)] } ?? []))
    }

    /// The keys of a section the scene's own `[style]` writes.
    public static func overrides(_ section: StyleSection, in file: SceneFile) -> Set<String> {
        Set((file.value(at: address(section)) as? [String: Any] ?? [:]).keys)
    }

    public static func overridden(_ section: StyleSection, _ key: String, in file: SceneFile) -> Bool {
        overrides(section, in: file).contains(key)
    }

    /// Whether the scene overrides anything of its style.
    public static func hasOverrides(in file: SceneFile) -> Bool {
        StyleSection.allCases.contains { !overrides($0, in: file).isEmpty } || file.value(at: "style.gradient") != nil
    }

    /// One key written under the scene's `[style]`, starting the section's table where the scene has none.
    static func write(_ value: Any, _ section: StyleSection, _ key: String, in file: inout SceneFile) throws {
        if file.value(at: address(section)) != nil {
            try file.set(value, at: address(section, key))
        } else {
            try file.set([(key, value)] as [(String, Any)], at: address(section))
        }
    }

    /// One key taken out of the scene's `[style]`, and with its last key the table it was in.
    static func erase(_ section: StyleSection, _ key: String, in file: inout SceneFile) throws {
        guard overridden(section, key, in: file) else { return }
        try file.remove(at: address(section, key))
        if overrides(section, in: file).isEmpty, file.value(at: address(section)) != nil { try file.remove(at: address(section)) }
        if let style = file.value(at: "style") as? [String: Any], style.isEmpty { try file.remove(at: "style") }
    }

    static func eraseAll(in file: inout SceneFile) throws {
        for section in StyleSection.allCases {
            for key in overrides(section, in: file).sorted() { try erase(section, key, in: &file) }
        }
        // The gradients the scene names, its own `[style.gradient.<name>]` tables: each key, then each table emptied.
        let gradients = SceneFile.Address([.key("style"), .key("gradient")])
        if let given = file.value(at: gradients) as? [String: Any] {
            for name in given.keys.sorted() {
                let table = gradients + name
                for key in ((file.value(at: table) as? [String: Any]) ?? [:]).keys.sorted() { try file.remove(at: table + key) }
                try file.remove(at: table)
            }
            // A `[style.gradient.<name>]` header makes `style.gradient` without a table of its own.
            if file.value(at: gradients) != nil { try file.remove(at: gradients) }
            if let style = file.value(at: "style") as? [String: Any], style.isEmpty { try file.remove(at: "style") }
        }
    }

    // MARK: The edits

    /// A number typed or stepped, held to the field's range.
    public static func set(_ field: StyleField, to number: Double) -> Edit {
        var x = number
        if case .number(let range, _, _) = field.control { x = min(max(x, range.lowerBound), range.upperBound) }
        return Edit(field.name) { try write(x, field.section, field.key, in: &$0) }
    }

    /// A word chosen, a face's PostScript name, or a color as hex. A color that is not six hex digits writes
    /// nothing; an optional color emptied removes the scene's key.
    public static func set(_ field: StyleField, to text: String) -> Edit {
        Edit(field.name) { file in
            switch field.control {
            case .color:
                if let hex = hex(text) { try write(hex, field.section, field.key, in: &file) }
            case .optionalColor:
                if text.trimmingCharacters(in: .whitespaces).isEmpty { try erase(field.section, field.key, in: &file) }
                else if let hex = hex(text) { try write(hex, field.section, field.key, in: &file) }
            case .choice(let words):
                if words.contains(text) { try write(text, field.section, field.key, in: &file) }
            case .font:
                let name = text.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { try write(name, field.section, field.key, in: &file) }
            case .number:
                if let x = Double(text.trimmingCharacters(in: .whitespaces)) { try set(field, to: x).make(&file) }
            }
        }
    }

    /// A role's color: `style.palette.<role>`.
    public static func setRole(_ role: String, to text: String) -> Edit {
        Edit("Palette Color") { file in
            if let hex = hex(text) { try write(hex, .palette, role, in: &file) }
        }
    }

    /// Add Role: a role the palette does not have, in the scene's own overrides.
    public static func addRole(_ role: String, _ text: String) -> Edit {
        Edit("Add Role") { file in
            if let hex = hex(text) { try write(hex, .palette, role, in: &file) }
        }
    }

    /// Removing a role, which only a role the scene's override added allows (`removable`).
    public static func removeRole(_ role: String) -> Edit {
        Edit("Remove Role") { try erase(.palette, role, in: &$0) }
    }

    /// One role's color put back to what the style says.
    public static func resetRole(_ role: String) -> Edit {
        Edit("Reset Palette Color") { try erase(.palette, role, in: &$0) }
    }

    /// One field put back to what the style says.
    public static func reset(_ field: StyleField) -> Edit {
        Edit("Reset \(field.name)") { try erase(field.section, field.key, in: &$0) }
    }

    /// A section's Reset: every key of that table the scene overrides, removed.
    public static func reset(_ section: StyleSection) -> Edit {
        Edit("Reset \(section.title)") { file in
            for key in overrides(section, in: file).sorted() { try erase(section, key, in: &file) }
        }
    }

    /// Revert to Style: every override of all five tables removed; the style the scene names stays.
    public static func revert() -> Edit {
        Edit("Revert to Style") { try eraseAll(in: &$0) }
    }

    /// Embed Style: every key of the look the scene is drawn in written as the scene's own `[style]` overrides,
    /// and `style.name` removed, as one edit, so the scene draws the same with no style file to read; its gradients
    /// too, each under `style.gradient`. A key the scene already overrides keeps its place. The one thing an
    /// override cannot say is that the ground has no
    /// second color, so a scene embedded this way and then drawn with a styles folder whose `tug.toml` gives
    /// `ground.to` takes that one key from it.
    public static func embed(_ style: Style) -> Edit {
        Edit("Embed Style") { file in
            for field in fields {
                if let v = value(field, in: style) { try write(v, field.section, field.key, in: &file) }
            }
            for row in palette(of: style) {
                try write(row.hex, .palette, row.role, in: &file)
                if let dark = row.dark { try write(dark, .palette, "\(row.role)-dark", in: &file) }
            }
            for name in style.gradients.keys.sorted() {
                let pairs = style.gradients[name]!.pairs
                if let given = file.value(at: "style.gradient") as? [String: Any] {
                    if given[name] == nil { try file.set(pairs, at: SceneFile.Address([.key("style"), .key("gradient"), .key(name)])) }
                } else {
                    try file.set([(name, pairs)] as [(String, Any)], at: SceneFile.Address([.key("style"), .key("gradient")]))
                }
            }
            if file.value(at: "style.name") != nil { try file.remove(at: "style.name") }
        }
    }

    // MARK: Colors and roles

    /// Six hex digits as the engine reads them, `#rrggbb` in lower case, from what was typed with or without the `#`.
    public static func hex(_ text: String) -> String? {
        var s = text.trimmingCharacters(in: .whitespaces).lowercased()
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, s.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        return "#" + s
    }

    /// A role's name as typed, or nil where it is none: letters, digits, `-` and `_`.
    public static func roleName(_ text: String) -> String? {
        let s = text.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty, s.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        return s
    }

    static let builtIn = ["blue", "amber", "green", "red", "gray", "white", "ink", "orange", "yellow", "teal", "violet", "pink"]

    /// The palette as rows: the built-in roles in their order, then the others by name, each with its `-dark` tone
    /// beside it. A `-dark` whose role the palette does not have is a row of its own.
    public static func palette(of style: Style) -> [PaletteRow] {
        let p = style.palette
        let heads = p.keys.filter { !$0.hasSuffix("-dark") || p[String($0.dropLast(5))] == nil }
        let ordered = builtIn.filter { heads.contains($0) } + heads.filter { !builtIn.contains($0) }.sorted()
        return ordered.map { PaletteRow(role: $0, hex: p[$0]!, dark: $0.hasSuffix("-dark") ? nil : p["\($0)-dark"]) }
    }

    /// The style the scene names, without the scene's overrides: what a Reset goes back to. Nil where it does not
    /// read.
    public static func base(of file: SceneFile, styles: URL?) -> Style? {
        try? Style.load(name: current(in: file), dir: styles, overrides: [:], folder: file.url?.deletingLastPathComponent())
    }

    /// Whether a role can be removed here: only one the scene's override added, since an override cannot take away
    /// a role the style has.
    public static func removable(_ role: String, in file: SceneFile, base: Style?) -> Bool {
        overridden(.palette, role, in: file) && base?.palette[role] == nil
    }

    // MARK: Fonts

    /// The families the Mac has, by name.
    public static func families() -> [String] {
        NSFontManager.shared.availableFontFamilies.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// A family's faces: what the typeface pop-up shows, and the PostScript name each writes.
    public static func faces(of family: String) -> [(face: String, postScript: String)] {
        (NSFontManager.shared.availableMembers(ofFontFamily: family) ?? []).compactMap { member in
            guard let postScript = member.first as? String else { return nil }
            return (member.count > 1 ? member[1] as? String ?? postScript : postScript, postScript)
        }
    }

    /// The family and face of a PostScript name, or nil for a font the Mac does not have.
    public static func face(of postScript: String) -> (family: String, face: String)? {
        guard let font = NSFont(name: postScript, size: 12), let family = font.familyName else { return nil }
        let face = faces(of: family).first { $0.postScript == font.fontName }?.face ?? font.fontName
        return (family, face)
    }

    /// What to say under a font the Mac does not have, which the engine draws in the built-in Plex Sans Bold
    /// without a word; nil for one it has.
    public static func missingFont(_ postScript: String) -> String? {
        face(of: postScript) == nil ? "This Mac has no font named \(postScript). It is drawn in IBM Plex Sans Bold." : nil
    }

    // MARK: Save as New Style

    static func number(_ x: Double) -> String {
        x == x.rounded() && abs(x) < 1e15 ? String(Int(x)) : "\(x)"
    }

    static func string(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    static func key(_ k: String) -> String {
        !k.isEmpty && k.allSatisfy { $0 == "_" || $0 == "-" || ($0.isASCII && ($0.isLetter || $0.isNumber)) } ? k : string(k)
    }

    /// The text of a style file holding `style` whole: every key of all five tables, then its drawing table and its
    /// rows, then each gradient by name, under one comment line that says what it was saved from, so the file stands
    /// alone whatever the built-in values later become.
    public static func text(of style: Style, named name: String, from source: String) -> String {
        var lines = ["# \(name) — saved in Liven from \(source).", ""]
        lines.append("[ground]")
        for field in fields(of: .ground) {
            guard let v = value(field, in: style) else { continue }
            lines.append("\(field.key) = \((v as? Double).map(number) ?? string(v as? String ?? ""))")
        }
        lines += ["", "[palette]"]
        for row in palette(of: style) {
            lines.append("\(key(row.role)) = \(string(row.hex))")
            if let dark = row.dark { lines.append("\(key("\(row.role)-dark")) = \(string(dark))") }
        }
        for section in [StyleSection.shadow, .motion, .type] {
            lines += ["", "[\(section.rawValue)]"]
            for field in fields(of: section) {
                guard let v = value(field, in: style) else { continue }
                lines.append("\(field.key) = \((v as? Double).map(number) ?? string(v as? String ?? ""))")
            }
        }
        lines += [""] + style.drawing.lines(number)
        for name in style.gradients.keys.sorted() {
            lines += ["", "[gradient.\(key(name))]"]
            for (k, v) in style.gradients[name]!.pairs { lines.append("\(k) = \(literal(v))") }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// A gradient's value as a style file writes it.
    static func literal(_ v: Any) -> String {
        switch v {
        case let s as String: return string(s)
        case let b as Bool: return b ? "true" : "false"
        case let d as Double: return number(d)
        case let list as [Any]: return "[" + list.map(literal).joined(separator: ", ") + "]"
        default: return "\(v)"
        }
    }

    /// What the scene writes as `style.name` for a style saved at `saved`: its bare name where it is in the styles
    /// folder, its look's name (`ink`, `ink-night`) where it is a look file of a style folder standing in the styles
    /// folder, and otherwise a path ending `.toml`, relative to the scene's folder where the two share one above
    /// the disk's root, and whole where they do not.
    public static func reference(to saved: URL, from scene: URL, styles: URL?) -> String {
        let file = saved.standardizedFileURL
        if let styles, file.deletingLastPathComponent().path == styles.standardizedFileURL.path, file.pathExtension == "toml" {
            return file.deletingPathExtension().lastPathComponent
        }
        if let styles, let held = StyleFolder.holding(look: file),
           held.url.deletingLastPathComponent().path == styles.standardizedFileURL.path, let look = held.look(ofFile: file) {
            return look
        }
        return FilePaths.path(to: file, from: scene)
    }

    /// The one edit that follows the save: the scene names the new style, and every override it held, which the new
    /// file now holds, is removed.
    public static func adopt(_ reference: String) -> Edit {
        Edit("Save as New Style") { file in
            if current(in: file) != reference { try file.set(reference, at: "style.name") }
            try eraseAll(in: &file)
        }
    }
}
