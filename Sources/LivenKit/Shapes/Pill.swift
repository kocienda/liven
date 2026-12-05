import AppKit

/// A capsule with a glyph at its left end and a word: the session's ring-and-dot, the commit's node on its line.
struct Pill: Shape {
    enum Glyph: String { case session, commit }
    let fill: CGColor
    let glyph: Glyph?
    let word: String?

    init(_ t: Table, _ env: Env) throws {
        fill = try env.style.color(try t.string("color") ?? "blue")
        if let g = try t.string("glyph") {
            guard let known = Glyph(rawValue: g) else { throw LivenError("a pill's `glyph` is session or commit") }
            glyph = known
        } else {
            glyph = nil
        }
        word = try t.string("word")
    }

    /// The capsule, and its word where that is wider than the room it is centered in.
    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? {
        let w = f.w, h = f.h
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h).standardized
        guard let word else { return rect }
        let size = h * 0.5
        let left = -w / 2 + h * (glyph == nil ? 0.4 : 0.9), right = w / 2 - h * 0.4
        return rect.union(wordInk(word, font: env.type(size), left: left, right: right, size: size))
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let w = f.w, h = f.h
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        ctx.setFillColor(f.tint?.color?.flat ?? fill)
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: h / 2, cornerHeight: h / 2, transform: nil))
        ctx.fillPath()
        let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        // The glyph, in a box as tall as the pill, at its left end.
        let gx = -w / 2 + h * 0.52, r = h * 0.2, stroke = h * 0.075
        ctx.setStrokeColor(white)
        ctx.setFillColor(white)
        ctx.setLineWidth(stroke)
        ctx.setLineCap(.round)
        switch glyph {
        case .session:
            ctx.strokeEllipse(in: CGRect(x: gx - r, y: -r, width: 2 * r, height: 2 * r))
            ctx.fillEllipse(in: CGRect(x: gx - r * 0.42, y: -r * 0.42, width: r * 0.84, height: r * 0.84))
        case .commit:
            let n = r * 0.62
            ctx.strokeEllipse(in: CGRect(x: gx - n, y: -n, width: 2 * n, height: 2 * n))
            ctx.move(to: CGPoint(x: gx - r * 1.35, y: 0)); ctx.addLine(to: CGPoint(x: gx - n, y: 0))
            ctx.move(to: CGPoint(x: gx + n, y: 0)); ctx.addLine(to: CGPoint(x: gx + r * 1.35, y: 0))
            ctx.strokePath()
        case nil:
            break
        }
        // The word, centered in the room right of the glyph.
        if let word {
            let size = h * 0.5
            let left = -w / 2 + h * (glyph == nil ? 0.4 : 0.9), right = w / 2 - h * 0.4
            drawWord(ctx, word, font: env.type(size), color: .white, left: left, right: right, size: size)
        }
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let w = f.w, h = f.h
        let box = CGSize(width: w, height: h)
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        var ops: [PaintOp] = [.fill(CGPath(roundedRect: rect, cornerWidth: h / 2, cornerHeight: h / 2, transform: nil), rule: .winding, ink: .color(f.tint?.color?.flat ?? fill), box: box)]
        let white = Fill.color(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        let gx = -w / 2 + h * 0.52, r = h * 0.2
        let line = StrokeStyle(width: h * 0.075, cap: .round)
        switch glyph {
        case .session:
            ops.append(.stroke(CGPath(ellipseIn: CGRect(x: gx - r, y: -r, width: 2 * r, height: 2 * r), transform: nil), line, ink: white, box: box, lineSpace: nil))
            ops.append(.fill(CGPath(ellipseIn: CGRect(x: gx - r * 0.42, y: -r * 0.42, width: r * 0.84, height: r * 0.84), transform: nil), rule: .winding, ink: white, box: box))
        case .commit:
            let n = r * 0.62
            ops.append(.stroke(CGPath(ellipseIn: CGRect(x: gx - n, y: -n, width: 2 * n, height: 2 * n), transform: nil), line, ink: white, box: box, lineSpace: nil))
            let ends = CGMutablePath()
            ends.move(to: CGPoint(x: gx - r * 1.35, y: 0)); ends.addLine(to: CGPoint(x: gx - n, y: 0))
            ends.move(to: CGPoint(x: gx + n, y: 0)); ends.addLine(to: CGPoint(x: gx + r * 1.35, y: 0))
            ops.append(.stroke(ends, line, ink: white, box: box, lineSpace: nil))
        case nil:
            break
        }
        if let word {
            let size = h * 0.5
            let left = -w / 2 + h * (glyph == nil ? 0.4 : 0.9), right = w / 2 - h * 0.4
            let glyphs = wordGlyphs(word, font: env.type(size), left: left, right: right, size: size)
            let letters = glyphOutline(glyphs)
            if !letters.isEmpty { ops.append(.fill(letters, rule: .winding, ink: white, box: box)) }
            ops += colorGlyphOps(glyphs)
        }
        return ops
    }
}
