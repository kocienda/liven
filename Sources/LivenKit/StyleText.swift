import Foundation

/// A style as `liven style` prints it: every value it draws with, the ones its file leaves out included, written as
/// the style file that would say them all. And the style an argument names: a built-in or a library style by name,
/// a style file, or the style a scene is drawn in, its `[style]` overrides applied.
public extension Style {
    /// The keys a style file may write at its top level, and so the keys that tell a style file from a scene.
    static let fileKeys: Set<String> = ["name", "twin", "ground", "palette", "shadow", "motion", "type", "gradient", "drawing", "label", "pen", "material"]

    /// The style `argument` names. With none, the style `style` names, else `tug`. A file that holds only a style's
    /// keys is that style; any other file is a scene, and the style is the one it is drawn in, or `style` in its place
    /// as `--style` would draw it. Anything else is a style's name, a built-in or a `<name>.toml` in `styles`.
    static func resolve(_ argument: String?, style: String? = nil, styles: URL?) throws -> Style {
        guard let argument else { return try load(name: style ?? "tug", dir: styles, overrides: [:]) }
        let url = URL(fileURLWithPath: argument)
        var folder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder), !folder.boolValue else {
            if style != nil { throw LivenError("--style is for a movie: `\(argument)` names a style already") }
            return try load(name: argument, dir: styles, overrides: [:])
        }
        let values = try sceneValues(try String(contentsOf: url, encoding: .utf8), at: url)
        if Set(values.keys).isSubset(of: fileKeys) {
            if style != nil { throw LivenError("--style is for a movie: `\(argument)` is a style file") }
            var named = values
            // A style folder's look is named by its folder, as `load` names it; a flat file by its own `name`, else
            // by the file's.
            let held = StyleFolder.holding(look: url)
            if let look = held?.look(ofFile: url) { named["name"] = look }
            else { named["name"] = named["name"] ?? url.deletingPathExtension().lastPathComponent }
            var read = try Style(Table(named, path: "style"), source: url.path)
            read.file = url
            read.folder = held
            return read
        }
        return try sceneStyle(Table(values, path: ""), at: url, style: style, styles: styles)
    }

    /// The style as TOML: its name and its twin, then its ground, palette, shadow, motion, type, drawing, label and pen, each
    /// value written out, and its gradients by name.
    var toml: String {
        var lines = ["name = \(Self.quoted(name))"]
        if let twin { lines.append("twin = \(Self.quoted(twin))") }
        lines += ["", "[ground]"]
        lines.append("color = \(Self.quoted(ground.first))")
        lines.append("line = \(Self.quoted(ground.line))")
        lines.append("pattern = \(Self.quoted(ground.pattern))")
        lines.append("pitch = \(ground.pitch)")
        lines.append("line_alpha = \(ground.lineAlpha)")
        lines.append("line_width = \(ground.lineWidth)")
        if let to = ground.to { lines.append("to = \(Self.quoted(to))") }
        if let second = ground.second { lines.append("second = \(Self.quoted(second))") }
        if let line = ground.secondLine { lines.append("second_line = \(Self.quoted(line))") }
        if ground.use != "first" { lines.append("use = \(Self.quoted(ground.use))") }
        lines += ["", "[palette]"]
        for role in palette.keys.sorted() { lines.append("\(Self.key(role)) = \(Self.quoted(palette[role]!))") }
        lines += ["", "[shadow]", "dx = \(shadow.dx)", "dy = \(shadow.dy)", "blur = \(shadow.blur)", "alpha = \(shadow.alpha)"]
        lines += ["", "[motion]", "flight = \(motion.flight)", "tuck = \(motion.tuck)", "clear = \(motion.clear)",
                  "move = \(motion.move)", "spin = \(motion.spin)", "jaunt = \(motion.jaunt)"]
        if !motion.carriage.isEmpty { lines.append("carriage = \(Move.written(carriage: motion.carriage))") }
        lines += ["", "[type]", "font = \(Self.quoted(font))"]
        lines += [""] + drawing.lines { "\($0)" }
        lines += [""] + label.lines { "\($0)" }
        lines += [""] + pen.lines(Self.quoted)
        for name in gradients.keys.sorted() {
            lines += ["", "[gradient.\(Self.key(name))]"]
            for (k, v) in gradients[name]!.pairs { lines.append("\(k) = \(Self.value(v))") }
        }
        if real != 0 || tone != 0 {
            lines += ["", "[material]"] + (real != 0 ? ["real = \(real)"] : []) + (tone != 0 ? ["tone = \(tone)"] : [])
        }
        for name in materials.keys.sorted() {
            lines += ["", "[material.\(Self.key(name))]"]
            let m = materials[name]!
            if let like = m.like { lines.append("like = \(Self.quoted(like))") }
            for k in Material.keys where m.written.contains(k) { lines.append("\(k) = \(m[k]!)") }
            for k in Material.Look.keys where m.written.contains(k) {
                if let word = m.look[k] as? String { lines.append("\(k) = \(Self.quoted(word))") }
                else if let n = m.look[k] as? Double { lines.append("\(k) = \(n)") }
            }
            if let p = m.pattern { lines.append("pattern = \(p.inline)") }
            if m.hasRealEnd {
                lines += ["", "[material.\(Self.key(name)).real]"]
                for k in Material.Look.keys {
                    if let word = m.realLook[k] as? String { lines.append("\(k) = \(Self.quoted(word))") }
                    else if let n = m.realLook[k] as? Double { lines.append("\(k) = \(n)") }
                }
                if !m.realPattern.isEmpty { lines.append("pattern = \(MaterialPattern(values: m.realPattern).inline)") }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// A gradient's value as TOML: a color, a number, a flag, or its stops.
    private static func value(_ v: Any) -> String {
        switch v {
        case let s as String: return quoted(s)
        case let b as Bool: return b ? "true" : "false"
        case let d as Double: return "\(d)"
        case let list as [Any]: return "[" + list.map(value).joined(separator: ", ") + "]"
        default: return "\(v)"
        }
    }

    /// A TOML basic string.
    private static func quoted(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case "\r": out += "\\r"
            default:
                if scalar.value < 0x20 || scalar.value == 0x7f { out += String(format: "\\u%04X", scalar.value) }
                else { out.unicodeScalars.append(scalar) }
            }
        }
        return out + "\""
    }

    /// A key, bare where TOML allows it and quoted where it does not.
    private static func key(_ text: String) -> String {
        let bare = !text.isEmpty && text.unicodeScalars.allSatisfy {
            ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "-" || $0 == "_"
        }
        return bare ? text : quoted(text)
    }
}
