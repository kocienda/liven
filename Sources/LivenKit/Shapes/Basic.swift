import AppKit
import LivenEngine

/// A window silhouette: a flat round rect with a title bar and its three dots, all a window needs to be a window.
/// The `pile` choreography draws its windows with `Window.ops`; a scene can use one as a plain shape.
struct Window: Shape {
    let fill: CGColor
    let radius: Double
    let numeral: String?
    let ink: CGColor

    init(_ t: Table, _ env: Env) throws {
        fill = try env.style.color(try t.string("color") ?? "blue")
        radius = try t.number("radius", or: 30)
        numeral = try t.string("numeral")
        ink = try env.style.color(try t.string("ink") ?? "ink")
    }

    /// The window below its title bar.
    func parts(w: Double, h: Double) -> [String: CGRect] {
        let bar = min(h * 0.12, 66)
        return ["body": CGRect(x: -w / 2, y: -h / 2 + bar, width: w, height: h - bar)]
    }

    /// The window, then its numeral inside its outline, centered under its bar.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let bar = min(f.h * 0.12, 66)
        var inside: [PaintOp] = []
        if let numeral {
            let size = min(f.w, f.h - bar) * 0.5
            let down = CGAffineTransform(translationX: 0, y: bar / 2)
            let glyphs = wordGlyphs(numeral, font: FontCatalog.fallback(size), left: 0, right: 0, size: size).map {
                PlacedGlyph(font: $0.font, glyph: $0.glyph, place: $0.place.concatenating(down))
            }
            let letters = glyphOutline(glyphs)
            if !letters.isEmpty { inside.append(.fill(letters, rule: .winding, ink: .color(ink), box: CGSize(width: f.w, height: f.h))) }
            inside += colorGlyphOps(glyphs)
        }
        return Window.ops(w: f.w, h: f.h, radius: radius, bar: bar, fill: f.tint?.color?.flat ?? fill, shadow: nil, inside: inside)
    }

    /// A window about the origin, as operations: its flat, flattened over `shadow` where it casts one, then
    /// inside its outline its bar, its three dots and whatever `inside` holds.
    static func ops(w: Double, h: Double, radius: Double, bar: Double, fill: CGColor, shadow: PaintShadow?, inside: [PaintOp] = []) -> [PaintOp] {
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        let box = rect.size
        let path = CGPath(roundedRect: rect, cornerWidth: min(radius, w / 2), cornerHeight: min(radius, h / 2), transform: nil)
        let flat = PaintOp.fill(path, rule: .winding, ink: .color(fill), box: box)
        var ops: [PaintOp] = shadow == nil ? [flat] : [.beginLayer(opacity: 1, shadow: shadow), flat, .endLayer]
        ops.append(.beginClip(path, rule: .winding))
        ops.append(.fill(CGPath(rect: CGRect(x: rect.minX, y: rect.minY, width: w, height: bar), transform: nil), rule: .winding, ink: .color(CGColor(gray: 0, alpha: 0.17)), box: box))
        let r = bar * 0.19
        let dots = CGMutablePath()
        for k in 0..<3 {
            dots.addEllipse(in: CGRect(x: rect.minX + bar * 0.42 + Double(k) * r * 3.1 - r, y: rect.minY + bar / 2 - r, width: 2 * r, height: 2 * r))
        }
        ops.append(.fill(dots, rule: .winding, ink: .color(CGColor(gray: 0, alpha: 0.34)), box: box))
        ops += inside
        ops.append(.endClip)
        return ops
    }
}

/// A round rect, or an ellipse, filled and stroked by the shared paint keys. With none of them it is filled in its
/// `color` and has no stroke, as it always was.
struct Block: Shape, Outlined {
    let paint: Paint
    /// Its corners' radius; a `frame.radius` formula's value stands in for it in each frame (`Scene.withRadius`).
    var radius: Double
    let disc: Bool

    init(_ t: Table, _ env: Env, disc: Bool) throws {
        paint = try Paint(t, env, color: "blue")
        radius = try t.number("radius", or: 24)
        self.disc = disc
    }

    func outline(w: Double, h: Double) -> CGPath {
        outline(w: w, h: h, geometry: 1)
    }

    func outline(w: Double, h: Double, geometry: Double) -> CGPath {
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        if disc { return CGPath(ellipseIn: rect, transform: nil) }
        let r = min(geometry == 1 ? radius : radius * geometry, w / 2, h / 2)
        return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    }
}

extension Block {
    /// Its three ways of drawing all fill and then stroke the one outline, bent where a hand redraws it.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let outline = outline(w: f.w, h: f.h, geometry: f.geometry)
        let path = f.wobble.flatMap { $0.amplitude > 0 ? $0.displace(outline) : nil } ?? outline
        return paint.at(f).ops(path, f)
    }
}

/// An SF Symbol in one flat color, fitted inside the box.
struct Symbol: Shape {
    let image: CGImage
    let fill: CGColor

    init(_ t: Table, _ env: Env) throws {
        let name = try t.require("name", try t.string("name"))
        let weights: [String: NSFont.Weight] = ["regular": .regular, "medium": .medium, "semibold": .semibold, "bold": .bold, "heavy": .heavy, "black": .black]
        let weightName = try t.string("weight") ?? "bold"
        guard let weight = weights[weightName] else { throw LivenError("a symbol's `weight` is one of \(weights.keys.sorted().joined(separator: ", "))") }
        let config = NSImage.SymbolConfiguration(pointSize: 512, weight: weight)
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) else {
            throw LivenError("no SF Symbol named `\(name)`")
        }
        var rect = CGRect(origin: .zero, size: symbol.size)
        guard let cg = symbol.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { throw LivenError("could not draw the SF Symbol `\(name)`") }
        image = cg
        fill = try env.style.color(try t.string("color") ?? "white")
    }

    /// The symbol's picture fitted as `draw` fits it, in the color wherever it has alpha.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let k = min(f.w / Double(image.width), f.h / Double(image.height))
        let w = Double(image.width) * k, h = Double(image.height) * k
        return [.image(image, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h).standardized, tint: f.tint?.color?.flat ?? fill, opacity: 1)]
    }
}

/// A word or a numeral, its letters as tall as the box: in the style's face, or in the face its `font` names from
/// the scene's fonts (`FontCatalog`), with `tracking` between its letters and its place the line's center, left
/// or right by `align`, and in capitals, lower case or title case by `case`. Its letters' contours are an outline,
/// in reading order, which a stroke follows and a clip, a boolean, a move `along` it and a `draw` read; `case`
/// changes the letters before the line is set, so all of them see the cased letters. Text that asks for none of
/// that, a color alone, is set as a line of type exactly as it always was; with a stroke, a gradient or a `draw`
/// it is painted from its outline, and a `draw` fills each letter as its contours are finished.
struct Word: Shape, Outlined {
    /// The letters set: the file's `text` in its `case`, or a `frame.text` formula's in this frame.
    var text: String
    /// The `text` as the file writes it.
    let asWritten: String
    let paint: Paint
    /// The face `font` names; nil for the style's.
    let face: FontCatalog.Face?
    /// More space between letters, in thousandths of the size.
    let tracking: Double
    let align: WordAlign
    /// Its `case`, which a `frame.text` formula's line is set in too.
    let letters: WordCase?
    /// Its `wrap`, the width no line is wider than, as a share of the size it is written at; nil for one line.
    let wrap: Double?
    /// Its `leading`, one line's baseline to the next, as a share of the size.
    let leading: Double
    /// Its `bullet`, the color of the disc a point starts with, standing `hang` (a share of the size) left of the
    /// text's left edge on its first line; nil for none.
    let bullet: CGColor?
    let hang: Double
    /// The style's face at a size, for text that names no `font`.
    let type: (Double) -> NSFont

    /// The pen a `draw` writes a letter with where the text has no stroke of its own, as a share of its size.
    static let pen = 0.025

    init(_ t: Table, _ env: Env) throws {
        // A number is set as it reads, a whole one without `.0`: what `text = "$score"` gives over a row whose
        // score is a number.
        if let v = t.values["text"], !(v is Bool), !(v is String), let n = Table.double(v) {
            asWritten = CastMembers.written(n)
        } else if let v = t.values["text"], !(v is String), !t.note("text").isEmpty {
            // A formula gave neither a word nor a number.
            throw LivenError("\(t.here("text")) must be a word or a number" + t.note("text"))
        } else {
            asWritten = try t.require("text", try t.string("text"))
        }
        if let name = try t.string("case") {
            guard let letters = WordCase(rawValue: name) else { throw LivenError("\(t.here("case")) is one of upper, lower, title") }
            self.letters = letters
            text = letters.apply(asWritten)
        } else {
            letters = nil
            text = asWritten
        }
        paint = try Paint(t, env, color: "white")
        type = { env.type($0) }
        if let name = try t.string("font") {
            guard let found = env.fontCatalog.face(named: name) else {
                throw LivenError("\(t.here("font")): no font `\(name)` in `fonts/` beside the movie, in the library's `fonts/`, built in or on this Mac (`liven fonts` lists them)")
            }
            face = found
        } else {
            face = nil
        }
        tracking = try t.number("tracking", or: 0)
        let side = try t.string("align") ?? WordAlign.center.rawValue
        guard let align = WordAlign(rawValue: side) else { throw LivenError("\(t.here("align")) is one of center, left, right") }
        self.align = align
        // `wrap` and `hang` are written in px at the size the text is written at, and kept as shares of it, so a text
        // in a scaled group wraps where it did.
        let written = Word.writtenSize(t)
        if let w = try t.number("wrap") {
            guard w > 0 else { throw LivenError("\(t.here("wrap")) is the width in px no line is wider than, above 0") }
            wrap = w / written
        } else {
            wrap = nil
        }
        leading = try t.number("leading", or: WordWrap.leading)
        guard leading > 0 else { throw LivenError("\(t.here("leading")) is the space from a line's baseline to the next, as a share of the size, above 0") }
        if let name = try t.string("bullet") {
            guard align == .left else { throw LivenError("\(t.here("bullet")): a point starts at its left edge, so a text with a `bullet` is `align = \"left\"`") }
            bullet = try env.style.color(name)
            hang = try t.number("hang", or: 28) / written
        } else {
            if t.has("hang") { throw LivenError("\(t.here("hang")) is how far a `bullet` stands left of the text, and this text has none") }
            bullet = nil
            hang = 0
        }
    }

    /// The size a text's table writes: its `size`'s height, or its one number.
    static func writtenSize(_ t: Table) -> Double {
        if let n = Table.double(t.values["size"]), n > 0 { return n }
        if let pair = t.values["size"] as? [Any], pair.count == 2, let h = Table.double(pair[1]), h > 0 { return h }
        return 1
    }

    var characters: Int? { text.count }

    /// The text with `line` set in place of its own, in its `case`: what a `frame.text` formula draws.
    func setting(_ line: String) -> Word {
        var w = self
        w.text = letters?.apply(line) ?? line
        return w
    }

    /// The glyphs' outlines when the letters are `h` tall, one path a glyph in reading order; `shown` keeps the
    /// first so many characters, for a line that is typing on.
    func glyphs(h: Double, shown: Int? = nil) -> [CGPath] {
        wordOutlines(text, shown: shown, font: face?.font(h) ?? type(h), left: 0, right: 0, size: h, kern: tracking * h / 1000, align: align, wrap: wrap.map { $0 * h }, leading: leading)
    }

    /// The fonts the letters are set in when they are `h` tall: the text's face, and any other a character it lacks
    /// is set in.
    func fonts(h: Double) -> [CTFont] {
        wordFonts(text, font: face?.font(h) ?? type(h), kern: tracking * h / 1000)
    }

    func outline(w: Double, h: Double) -> CGPath { outline(h: h, shown: nil) }

    func outline(h: Double, shown: Int?) -> CGPath {
        let whole = CGMutablePath()
        for glyph in glyphs(h: h, shown: shown) { whole.addPath(glyph) }
        return whole
    }

    /// Its paint in this frame: the one a move or an accent has reached, or its own, its lines at the frame's factor.
    func painted(_ f: ShapeFrame) -> Paint { paint.at(f) }

    /// Whether a frame is painted from the outline: text with a stroke, a gradient or a `draw`, and text in a look
    /// a hand may redraw, at rest too, so it does not change face as it starts and stops.
    func outlined(_ f: ShapeFrame, _ paint: Paint) -> Bool {
        if paint.stroke != nil || f.draws || f.wobble != nil { return true }
        if case .color = paint.fill { return false }
        return true
    }

    /// Whether a frame is set as a line of type, by Core Text's own line drawing: text in one color that is not
    /// painted from its outline.
    func setAsType(_ f: ShapeFrame) -> Bool {
        let paint = painted(f)
        if outlined(f, paint) { return false }
        if case .color = paint.fill { return true }
        return false
    }

    /// How far below the shape's origin its baseline stands when the letters are `h` tall.
    func baseline(h: Double) -> Double {
        Double((face?.font(h) ?? type(h)).xHeight) / 2 + h * 0.02
    }

    /// The line's outline in this frame, bent by the hand where one redraws it, and for a text with a `draw` the
    /// letters whose contours the share drawn has finished and the part of the next one's reached so far.
    func written(_ f: ShapeFrame) -> (whole: CGPath, finished: CGPath, writing: CGPath?) {
        let glyphs = glyphs(h: f.h, shown: f.typed).map { f.wobble?.displace($0) ?? $0 }
        let whole = CGMutablePath()
        for glyph in glyphs { whole.addPath(glyph) }
        let finished = CGMutablePath()
        guard f.draws else { return (whole, finished, nil) }
        let lengths = glyphs.map { PathMeasure($0).length }
        let reached = f.drawn * lengths.reduce(0, +)
        var before = 0.0
        var writing: CGPath?
        for (glyph, length) in zip(glyphs, lengths) {
            if f.drawn > 0, reached >= before + length - 1e-6 {
                finished.addPath(glyph)
            } else if writing == nil, reached > before, length > 0 {
                writing = PathMeasure(glyph).trimmed(to: (reached - before) / length)
            }
            before += length
        }
        return (whole, finished, writing)
    }

    /// What `draw` paints, as operations. A line of type in one color is one fill of its letters' outlines, and a
    /// picture for each glyph Core Text draws in color, which has no outline. Text painted from its outline is
    /// that outline filled and stroked; with a `draw`, the finished letters filled and then the stroke as far as
    /// it has been drawn or, with no stroke, the pen's thin line along the letter being written, in the fill.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        try bulletOps(f) + letterOps(f, env)
    }

    /// A point's bullet: a disc in its color, centered on the first line's x-height, its left edge `hang` left of
    /// the text. Nothing for a text with no `bullet`, or one typing on that has shown nothing yet.
    func bulletOps(_ f: ShapeFrame) -> [PaintOp] {
        guard let bullet, f.typed != 0 else { return [] }
        let d = WordWrap.bullet * f.h
        let disc = CGPath(ellipseIn: CGRect(x: -hang * f.h, y: -d / 2, width: d, height: d), transform: nil)
        return [.fill(disc, rule: .winding, ink: .color(bullet), box: CGSize(width: f.w, height: f.h))]
    }

    func letterOps(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let paint = painted(f)
        guard !outlined(f, paint), case .color = paint.fill else {
            if f.hand { return handOps(f, paint) }
            let (whole, finished, writing) = written(f)
            guard f.draws else { return paint.fillOps(whole, w: f.w, h: f.h) + paint.strokeOps(whole, w: f.w, h: f.h) }
            var ops = finished.isEmpty ? [] : paint.fillOps(finished, w: f.w, h: f.h)
            if paint.stroke != nil {
                ops += paint.strokeOps(whole, w: f.w, h: f.h, drawn: f.drawn)
            } else if let writing, let fill = paint.fill {
                ops.append(.stroke(writing, StrokeStyle(width: max(1, f.h * Word.pen), cap: .round, join: .round), ink: fill, box: CGSize(width: f.w, height: f.h), lineSpace: nil))
            }
            return ops
        }
        let placed = wordGlyphs(text, shown: f.typed, font: face?.font(f.h) ?? type(f.h), left: 0, right: 0, size: f.h, kern: tracking * f.h / 1000, align: align, wrap: wrap.map { $0 * f.h }, leading: leading)
        return paint.fillOps(glyphOutline(placed), w: f.w, h: f.h) + colorGlyphOps(placed)
    }

    /// The text written by hand to the share drawn: the letters in turn, each given time by its weight. The letter
    /// being written is painted only under the pen's line so far, `handReach` times as wide as the letter is there,
    /// or for one marked for the wipe, across its box from the left as far as its share has reached; then the
    /// finished letters whole.
    func handOps(_ f: ShapeFrame, _ paint: Paint) -> [PaintOp] {
        let letters = handLetters(h: f.h, shown: f.typed).map { l in f.wobble.map { HandLetter(outline: $0.displace(l.outline), pen: l.pen, weight: l.weight) } ?? l }
        let total = letters.reduce(0) { $0 + $1.weight }
        guard f.drawn > 0, total > 0 else { return [] }
        let reached = f.drawn * total
        var before = 0.0
        let finished = CGMutablePath()
        var ops: [PaintOp] = []
        for letter in letters {
            defer { before += letter.weight }
            let share = (reached - before) / letter.weight
            if share >= 1 - 1e-9 {
                finished.addPath(letter.outline)
                continue
            }
            guard share > 0 else { break }
            let inside: CGPath
            if letter.pen.wipe {
                let box = letter.outline.boundingBoxOfPath
                inside = CGPath(rect: CGRect(x: box.minX, y: box.minY, width: box.width * share, height: box.height), transform: nil)
            } else {
                inside = letter.pen.covered(share, reach: Word.handReach)
            }
            ops.append(.beginClip(inside, rule: .winding))
            ops += paint.fillOps(letter.outline, w: f.w, h: f.h) + paint.strokeOps(letter.outline, w: f.w, h: f.h)
            ops.append(.endClip)
        }
        if !finished.isEmpty { ops += paint.fillOps(finished, w: f.w, h: f.h) + paint.strokeOps(finished, w: f.w, h: f.h) }
        return ops
    }

    /// How wide the pen's line reveals a letter, as a multiple of the letter's own width at each point: a little
    /// over it, so the reveal reaches the letter's edges where the middle line is not quite central.
    static let handReach = 1.35

    /// One letter to be written by hand: its outline and its pen path where it stands, and its weight in the
    /// draw's time.
    struct HandLetter {
        let outline: CGPath
        let pen: PenPath
        let weight: Double
    }

    /// The letters a `draw` with `pen = "hand"` writes when they are `h` tall, in reading order, each with the pen
    /// path worked out from its glyph and moved to where it stands. A letter's weight is the length its pen
    /// travels, with a lift's worth for each lift; one marked for the wipe weighs its width.
    func handLetters(h: Double, shown: Int? = nil) -> [HandLetter] {
        let placed = wordGlyphs(text, shown: shown, font: face?.font(h) ?? type(h), left: 0, right: 0, size: h, kern: tracking * h / 1000, align: align, wrap: wrap.map { $0 * h }, leading: leading)
        return placed.compactMap { g in
            var place = g.place
            guard let outline = CTFontCreatePathForGlyph(g.font, g.glyph, &place), !outline.isEmpty else { return nil }
            let scale = CTFontGetSize(g.font) / CGFloat(CTFontGetUnitsPerEm(g.font))
            let pen = Handwriting.pen(g.font, glyph: g.glyph).applying(CGAffineTransform(scaleX: scale, y: scale).concatenating(g.place))
            let box = outline.boundingBoxOfPath
            let weight: Double
            if pen.wipe {
                weight = box.width
            } else {
                let lifts = pen.strokes.dropFirst().filter(\.lifted).count
                weight = pen.strokes.reduce(0) { $0 + $1.length } + Double(lifts) * Handwriting.lift * max(box.width, box.height)
            }
            return HandLetter(outline: outline, pen: pen, weight: max(weight, 1e-6))
        }
    }
}

/// A PNG beside the scene file (or anywhere, by an absolute path). One a cast member file names is beside the cast member:
/// `CastMembers.expand` writes its path out in full before the shape is made.
struct Picture: Shape {
    let image: CGImage
    /// The file it was read from, which `Scene.init` adds to the movie's sources at the shape's place among them:
    /// shapes are made on several threads, so a shape writes nothing of the `Env`.
    let url: URL

    init(_ t: Table, _ env: Env) throws {
        let path = try t.require("path", try t.string("path"))
        // A relative path is read from the scene's folder, then from beside each file the scene refers to.
        let places = path.hasPrefix("/") ? [URL(fileURLWithPath: path)] : [env.folder.appendingPathComponent(path)] + env.referredFolders.map { $0.appendingPathComponent(path) }
        let url = places.first { FileManager.default.fileExists(atPath: $0.path) } ?? places[0]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            throw LivenError("cannot read the picture \(places.map(\.path).joined(separator: ", "))")
        }
        image = img
        self.url = url
    }

    var aspect: Double? { Double(image.height) / Double(image.width) }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        [.image(image, in: CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h).standardized, tint: nil, opacity: 1)]
    }
}
