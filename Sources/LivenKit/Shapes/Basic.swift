import AppKit

/// A window silhouette: a flat round rect with a title bar and its three dots, all a window needs to be a window.
/// The `pile` choreography draws its windows with `Window.paint`; a scene can use one as a plain shape.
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

    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? {
        // The numeral is set as large as the window lets it be, and a long one is wider than the window.
        numeral == nil ? CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h).standardized : nil
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let bar = min(f.h * 0.12, 66)
        Window.paint(ctx, w: f.w, h: f.h, radius: radius, bar: bar, fill: f.tint?.color?.flat ?? fill, shadow: false)
        if let numeral {
            let size = min(f.w, f.h - bar) * 0.5
            let font = FontCatalog.fallback(size)
            ctx.saveGState()
            ctx.translateBy(x: 0, y: bar / 2)
            drawWord(ctx, numeral, font: font, color: NSColor(cgColor: ink) ?? .black, left: 0, right: 0, size: size)
            ctx.restoreGState()
        }
    }

    /// The window, then its numeral inside its outline, set where `draw` sets it.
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

    /// What `paint` paints, as operations: the window's flat, flattened over `shadow` where it casts one, then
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

    /// The window about the origin, clipped to its outline on return (the caller restores the state). `scale` is
    /// how many times its size the frame is drawn, which the shadow is multiplied by.
    static func paint(_ ctx: CGContext, w: Double, h: Double, radius: Double, bar: Double, fill: CGColor, shadow: Bool, scale: Double = 1) {
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        let path = CGPath(roundedRect: rect, cornerWidth: min(radius, w / 2), cornerHeight: min(radius, h / 2), transform: nil)
        ctx.saveGState()
        // A soft shadow so one flat reads apart from the flat under it.
        if shadow { ctx.setShadow(offset: CGSize(width: 0, height: 14 * scale), blur: 36 * scale, color: CGColor(gray: 0, alpha: 0.5)) }
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.17))
        ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: w, height: bar))
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.34))
        let r = bar * 0.19
        for k in 0..<3 {
            ctx.fillEllipse(in: CGRect(x: rect.minX + bar * 0.42 + Double(k) * r * 3.1 - r, y: rect.minY + bar / 2 - r, width: 2 * r, height: 2 * r))
        }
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

    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? {
        let reach = paint.at(f).reach + (f.wobble?.amplitude ?? 0)
        return CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h).standardized.insetBy(dx: -reach, dy: -reach)
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let outline = outline(w: f.w, h: f.h, geometry: f.geometry)
        if let hand = f.wobble, hand.amplitude > 0 {
            // A hand's redrawing, by the shared paint path, of the outline it bends.
            let bent = hand.displace(outline)
            let paint = paint.at(f)
            paint.fill(ctx, bent, w: f.w, h: f.h)
            paint.stroke(ctx, bent, w: f.w, h: f.h, drawn: f.drawn)
            return
        }
        if f.tint != nil {
            // A paint a move or an accent has reached, drawn by the shared paint path.
            let paint = paint.at(f)
            paint.fill(ctx, outline, w: f.w, h: f.h)
            paint.stroke(ctx, outline, w: f.w, h: f.h, drawn: f.drawn)
            return
        }
        let paint = paint.at(f)
        if case .color(let fill) = paint.fill {
            // A color is drawn exactly as it was before a rect or a disc had a stroke, so no frame of one moves.
            let rect = CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h)
            ctx.setFillColor(fill)
            if disc {
                ctx.fillEllipse(in: rect)
            } else {
                ctx.addPath(outline)
                ctx.fillPath()
            }
        } else {
            paint.fill(ctx, outline, w: f.w, h: f.h)
        }
        paint.stroke(ctx, outline, w: f.w, h: f.h, drawn: f.drawn)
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

    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? { CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h).standardized }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let k = min(f.w / Double(image.width), f.h / Double(image.height))
        let w = Double(image.width) * k, h = Double(image.height) * k
        // The symbol is a template: draw it, then keep the color only where it drew.
        ctx.saveGState()
        ctx.beginTransparencyLayer(in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h).standardized.insetBy(dx: -2, dy: -2), auxiliaryInfo: nil)
        ctx.saveGState()
        ctx.translateBy(x: -w / 2, y: h / 2)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.restoreGState()
        ctx.setBlendMode(.sourceIn)
        ctx.setFillColor(f.tint?.color?.flat ?? fill)
        ctx.fill(CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        ctx.endTransparencyLayer()
        ctx.restoreGState()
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
        wordOutlines(text, shown: shown, font: face?.font(h) ?? type(h), left: 0, right: 0, size: h, kern: tracking * h / 1000, align: align)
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

    /// The whole line's box, typing on or not, with the reach of its stroke and of the pen a `draw` writes it with.
    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? {
        let box = wordInk(text, font: face?.font(f.h) ?? type(f.h), left: 0, right: 0, size: f.h, kern: tracking * f.h / 1000, align: align)
        let reach = painted(f).reach + abs(f.h) * Word.pen + (f.wobble?.amplitude ?? 0)
        return box.insetBy(dx: -reach, dy: -reach)
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let paint = painted(f)
        guard !outlined(f, paint), case .color(let fill) = paint.fill else { return drawOutline(ctx, f, paint) }
        let color = NSColor(cgColor: fill) ?? .white
        let font = face?.font(f.h) ?? env.type(f.h)
        let kern = tracking * f.h / 1000
        if let typed = f.typed {
            drawWordStart(ctx, text, shown: typed, font: font, color: color, left: 0, right: 0, size: f.h, kern: kern, align: align)
        } else {
            drawWord(ctx, text, font: font, color: color, left: 0, right: 0, size: f.h, kern: kern, align: align)
        }
    }

    /// The text painted from its outline. With no `draw` it is the outline filled and stroked. With one, the stroke
    /// runs along the letters in order to the share drawn, and a letter is filled once all its contours are drawn;
    /// text with no stroke of its own is written by a thin pen in its fill, which a finished letter no longer shows.
    func drawOutline(_ ctx: CGContext, _ f: ShapeFrame, _ paint: Paint) {
        if f.hand { return drawHand(ctx, f, paint) }
        let (whole, finished, writing) = written(f)
        guard f.draws else {
            paint.fill(ctx, whole, w: f.w, h: f.h)
            paint.stroke(ctx, whole, w: f.w, h: f.h)
            return
        }
        if !finished.isEmpty { paint.fill(ctx, finished, w: f.w, h: f.h) }
        if paint.stroke != nil {
            paint.stroke(ctx, whole, w: f.w, h: f.h, drawn: f.drawn)
        } else if let writing, let fill = paint.fill {
            ctx.saveGState()
            ctx.addPath(writing)
            ctx.setLineWidth(max(1, f.h * Word.pen))
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.replacePathWithStrokedPath()
            fill.fillAdded(ctx, rule: .winding, w: f.w, h: f.h)
            ctx.restoreGState()
        }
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
        let placed = wordGlyphs(text, shown: f.typed, font: face?.font(f.h) ?? type(f.h), left: 0, right: 0, size: f.h, kern: tracking * f.h / 1000, align: align)
        return paint.fillOps(glyphOutline(placed), w: f.w, h: f.h) + colorGlyphOps(placed)
    }

    /// What `drawHand` paints: the letter being written, its fill and stroke inside the pen's line so far or the
    /// wipe's box, then the finished letters whole.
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
        let placed = wordGlyphs(text, shown: shown, font: face?.font(h) ?? type(h), left: 0, right: 0, size: h, kern: tracking * h / 1000, align: align)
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

    /// The text written by hand to the share drawn: the letters in turn, each given time by its weight. A finished
    /// letter is painted whole; the one being written is painted only under the pen's line so far, `handReach`
    /// times as wide as the letter is there, or for one marked for the wipe, across its box from the left as far
    /// as its share has reached.
    func drawHand(_ ctx: CGContext, _ f: ShapeFrame, _ paint: Paint) {
        // Each letter bent by the hand; the pen's line is left as worked out, its reach a little over the letter.
        let letters = handLetters(h: f.h, shown: f.typed).map { l in f.wobble.map { HandLetter(outline: $0.displace(l.outline), pen: l.pen, weight: l.weight) } ?? l }
        let total = letters.reduce(0) { $0 + $1.weight }
        guard f.drawn > 0, total > 0 else { return }
        let reached = f.drawn * total
        var before = 0.0
        let finished = CGMutablePath()
        for letter in letters {
            defer { before += letter.weight }
            let share = (reached - before) / letter.weight
            if share >= 1 - 1e-9 {
                finished.addPath(letter.outline)
                continue
            }
            guard share > 0 else { break }
            ctx.saveGState()
            if letter.pen.wipe {
                let box = letter.outline.boundingBoxOfPath
                ctx.clip(to: CGRect(x: box.minX, y: box.minY, width: box.width * share, height: box.height))
            } else {
                ctx.addPath(letter.pen.covered(share, reach: Word.handReach))
                ctx.clip(using: .winding)
            }
            paint.fill(ctx, letter.outline, w: f.w, h: f.h)
            paint.stroke(ctx, letter.outline, w: f.w, h: f.h)
            ctx.restoreGState()
        }
        if !finished.isEmpty {
            paint.fill(ctx, finished, w: f.w, h: f.h)
            paint.stroke(ctx, finished, w: f.w, h: f.h)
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

    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? { CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h).standardized }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        ctx.saveGState()
        ctx.translateBy(x: -f.w / 2, y: f.h / 2)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: f.w, height: f.h))
        ctx.restoreGState()
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        [.image(image, in: CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h).standardized, tint: nil, opacity: 1)]
    }
}
