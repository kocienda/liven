import AppKit
import CoreText

/// What a font's file says may be done with its outlines: the embedding permission its `OS/2` table declares in
/// `fsType`, the 16 bits at byte 8. Bits 1 to 3 are the permission (2 Restricted License, 4 Preview & Print, 8
/// Editable, none of them Installable), bit 0 is reserved and read as nothing, and bit 9 (`0x0200`) allows only a
/// font's bitmaps to be embedded, in a table of version 2 or later, since bits 4 to 15 mean nothing before it. Where
/// a file sets more than one of bits 1 to 3, the least restrictive is the one it declares, as the specification of
/// the table's first versions says.
public enum FontEmbedding: Equatable, CaseIterable {
    /// No `OS/2` table, or one too short to hold `fsType`: nothing is known.
    case undeclared
    case installable
    case editable
    case previewAndPrint
    case restricted
    case bitmapOnly

    /// From an `OS/2` table's bytes; nil for a font that has none.
    public init(os2 table: Data?) {
        guard let table, table.count >= 10 else {
            self = .undeclared
            return
        }
        let bytes = [UInt8](table.prefix(10))
        let version = UInt16(bytes[0]) << 8 | UInt16(bytes[1])
        let fsType = UInt16(bytes[8]) << 8 | UInt16(bytes[9])
        if fsType & 0x0008 != 0 {
            self = version >= 2 && fsType & 0x0200 != 0 ? .bitmapOnly : .editable
        } else if fsType & 0x0004 != 0 {
            self = .previewAndPrint
        } else if fsType & 0x0002 != 0 {
            self = .restricted
        } else {
            self = version >= 2 && fsType & 0x0200 != 0 ? .bitmapOnly : .installable
        }
    }

    public init(font: CTFont) {
        self.init(os2: CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?)
    }

    /// Why a font's outlines are not written out as paths; nil where the file allows it, or says nothing.
    public var refusal: String? {
        switch self {
        case .undeclared, .installable, .editable:
            return nil
        case .restricted:
            return "its file declares Restricted License embedding, under which the font is not modified, embedded or exchanged without its owner's permission"
        case .previewAndPrint:
            return "its file allows Preview & Print embedding at most, which is for a document opened read-only, and paths in a scene are there to be edited"
        case .bitmapOnly:
            return "its file allows only its bitmaps to be embedded, and none of its outline data"
        }
    }
}

/// A `text` shape written as paths: a group that stands where the text stood and takes its name, holding one `path`
/// a glyph in reading order, each in a box of its own bounds. It is one way: the paths no longer know the text, its
/// font or its spacing. A font whose file restricts it is refused (`FontEmbedding`), and that is the only place the
/// font's outlines leave the font: a text drawn, drawn on or traced writes none.
///
/// The group carries the text's place, its `tilt`, `in`, `on`, `clip`, `trace`, its acts and `hide` and `lock`; each
/// path carries the text's paint, its `shadow` and its `index`, and the paths stand in the text's place in the
/// file, so they draw where it drew. A `draw`, a `type` and a `tuck` are not carried, a group having none.
public struct TextPaths {
    /// The group's name: the text's `id`, or one made from its words.
    public let group: String
    /// How many paths it holds.
    public let count: Int
    /// The text's keys that were not carried.
    public let dropped: [String]
    /// The group's address, once written.
    public var address: SceneFile.Address { SceneFile.Address([.key("group"), .key(group)]) }

    let text: SceneFile.Address
    let entry: Int
    let words: String
    let entries: [[(String, Any)]]
    let table: String
    let note: String?
    /// The text's entry as it was written when this was made.
    let source: String?

    /// The line that says what was made.
    public var report: String {
        "Converted `\(words)` to the group `\(group)`: \(count) path\(count == 1 ? "" : "s"), one a glyph"
            + (dropped.isEmpty ? "" : "; not carried: " + dropped.map { "`\($0)`" }.joined(separator: ", ")) + "."
    }

    /// The text at `address` of `file`, as `drawing`, the scene read from that file, sets it.
    public init(_ address: SceneFile.Address, in file: SceneFile, drawing: Drawing) throws {
        try self.init(address, in: file, drawing: drawing, embedding: { FontEmbedding(font: $0) })
    }

    init(_ address: SceneFile.Address, in file: SceneFile, drawing: Drawing, embedding: (CTFont) -> FontEmbedding) throws {
        guard address.steps.count == 2, case .key("shape") = address.steps[0], case .index(let n) = address.steps[1],
              let scene = drawing as? Scene, let actor = scene.actors.first(where: { $0.address == address }),
              let raw = file.value(at: address) as? [String: Any] else {
            throw LivenError("Convert to Paths takes a `text` among the scene's own `[[shape]]` entries, and `\(address)` is not one")
        }
        guard let word = actor.shape as? Word else {
            throw LivenError("`\(address)` is a `\(actor.kind)`: Convert to Paths takes a `text`")
        }
        if let why = Scene.framedTextRefusal(actor, address: address, doing: "Convert to Paths") { throw LivenError(why) }
        // The license first: nothing of a restricted font's outlines is read.
        try TextPaths.gate(word, h: actor.h, doing: "Convert to Paths", embedding: embedding)
        let glyphs = word.glyphs(h: actor.h)
        guard !glyphs.isEmpty else {
            throw LivenError("`\(address)` has no outline to convert: none of the characters of its `text` has contours")
        }

        // The keys as the engine read them: a template's under the shape's own.
        var base: [String: Any] = [:]
        if let like = raw["like"] as? String, let templates = drawing.env.referral?.templates ?? file.value(at: "template") as? [String: Any],
           let t = try? Templates.resolve(like, in: Table(templates, path: "template"), missing: { LivenError("") }) { base = t }
        let values = deepMerge(base, raw)
        func written(_ key: String) throws -> String {
            if base[key] == nil, let text = file.valueText(at: SceneFile.Address(address.steps + [.key(key)])) { return text }
            return try SceneFile.write(values[key]!)
        }

        let groups = Set(((file.value(at: "group") as? [String: Any]) ?? [:]).keys)
        let ids = Set(((file.value(at: "shape") as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String })
        let name = values["id"] as? String ?? TextPaths.name(for: word.asWritten, taken: groups.union(ids))

        var paint: [(String, Any)] = Paint.keys.compactMap { key in values[key].map { (key, $0) } }
        if values["color"] == nil { paint.insert(("color", "white"), at: 0) }
        var made: [[(String, Any)]] = []
        for glyph in glyphs {
            let b = glyph.boundingBoxOfPath
            let w = max((b.width * 100).rounded() / 100, 1), h = max((b.height * 100).rounded() / 100, 1)
            let at = [b.midX, b.midY].map { (Double($0) * 100).rounded() / 100 }
            // The box's top left, where `d` starts counting.
            let shift = CGAffineTransform(translationX: -(at[0] - w / 2), y: -(at[1] - h / 2))
            var e: [(String, Any)] = [("kind", "path"), ("in", name), ("d", PathData(glyph).applying(shift).written), ("box", [SVGImport.value(w), SVGImport.value(h)])]
            e += paint
            for key in ["shadow", "index"] { if let v = values[key] { e.append((key, v)) } }
            e.append(("at", at.map { SVGImport.value($0) }))
            e.append(("size", [SVGImport.value(w), SVGImport.value(h)]))
            made.append(e)
        }

        var lines = ["[group.\(SceneFile.writeKey(name))]"]
        if let corner = (values["corner"] as? [Any])?.compactMap({ Table.double($0) }), corner.count == 2 {
            lines.append("at = \(try SceneFile.write([SVGImport.value(corner[0] + actor.w / 2), SVGImport.value(corner[1] + actor.h / 2)]))")
        } else if values["at"] != nil {
            lines.append("at = \(try written("at"))")
        }
        // A group is sized by `scale`, so the text's `frame.size` is not carried; its `frame.at`, `tilt` and
        // `opacity` mean the same on the group, which stands where the text stood.
        var frameSize = false
        for key in Scene.groupKeys where key != "at" && values[key] != nil {
            if key == "frame", var frame = values["frame"] as? [String: Any], frame["size"] != nil {
                frameSize = true
                frame["size"] = nil
                if !frame.isEmpty { lines.append("frame = \(try SceneFile.write(frame))") }
                continue
            }
            lines.append("\(key) = \(try written(key))")
        }

        group = name
        count = made.count
        dropped = ["draw", "type", "tuck"].filter { values[$0] != nil } + (frameSize ? ["frame.size"] : [])
        text = address
        entry = n
        words = word.asWritten
        entries = made
        table = lines.joined(separator: "\n") + "\n"
        note = file.note(at: address)
        source = file.written(at: address)
    }

    /// Writes it: the paths in the text's place among the shapes, the text gone, and the group at the file's end
    /// with the text's note.
    public func apply(to file: inout SceneFile) throws {
        guard let count = (file.value(at: "shape") as? [Any])?.count, entry < count, file.written(at: text) == source else {
            throw LivenError("`\(text)` is no longer the text `\(words)`")
        }
        for e in entries { try file.append(e, to: "shape") }
        try file.delete(at: text)
        for i in entries.indices {
            try file.move(SceneFile.Address([.key("shape"), .index(count - 1 + i)]), to: entry + i)
        }
        let before = file.text
        try file.setText(before + (before.hasSuffix("\n") ? "\n" : "\n\n") + table)
        if let note { try file.setNote(note, at: address) }
    }

    /// The license gate a conversion runs before it reads anything of the font: refused, naming the font and the
    /// reason, where the file of any font the text is set in restricts what may be done with its outlines.
    static func gate(_ word: Word, h: Double, doing: String, embedding: (CTFont) -> FontEmbedding) throws {
        for font in word.fonts(h: h) {
            guard let why = embedding(font).refusal else { continue }
            let name = CTFontCopyPostScriptName(font) as String
            throw LivenError("\(doing) is refused for the font \(CTFontCopyDisplayName(font) as String) (`\(name)`): \(why). The text draws, draws on, writes by hand and traces as it is; what is refused is writing the font's outlines, or a line worked out from them, into the scene")
        }
    }

    /// A group's name from a text's words: its letters and digits in lower case, hyphens between, one the scene
    /// does not have.
    static func name(for text: String, taken: Set<String>) -> String {
        var base = ""
        for u in text.lowercased().unicodeScalars {
            if u.isASCII, CharacterSet.alphanumerics.contains(u) {
                base.unicodeScalars.append(u)
            } else if !base.isEmpty, !base.hasSuffix("-") {
                base += "-"
            }
        }
        base = String(base.prefix(24))
        while base.hasSuffix("-") { base.removeLast() }
        if base.isEmpty { base = "text" }
        var name = base, n = 2
        while taken.contains(name) {
            name = "\(base)-\(n)"
            n += 1
        }
        return name
    }
}

extension PathData {
    /// An outline Core Graphics holds, as subpaths of absolute segments.
    init(_ path: CGPath) {
        var subs: [Subpath] = []
        var current = CGPoint.zero
        func add(_ s: Segment, to p: CGPoint) {
            if subs.isEmpty || subs[subs.count - 1].closed { subs.append(Subpath(start: current)) }
            subs[subs.count - 1].segments.append(s)
            current = p
        }
        path.applyWithBlock { e in
            let pts = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint:
                current = pts[0]
                subs.append(Subpath(start: current))
            case .addLineToPoint: add(.line(pts[0]), to: pts[0])
            case .addQuadCurveToPoint: add(.quad(pts[0], pts[1]), to: pts[1])
            case .addCurveToPoint: add(.cubic(pts[0], pts[1], pts[2]), to: pts[2])
            case .closeSubpath:
                if let last = subs.last, !last.closed {
                    subs[subs.count - 1].closed = true
                    current = last.start
                }
            @unknown default: break
            }
        }
        self.init(subpaths: subs.filter { !$0.segments.isEmpty })
    }
}
