import CoreGraphics

/// A shape whose outline other things read: what a stroke follows, and what a clip, a boolean, a move `along` it, a
/// `draw` and the guides all take. The outline is about the shape's origin when it is `w` by `h`, in the top-down
/// space a shape draws in.
protocol Outlined {
    func outline(w: Double, h: Double) -> CGPath
    /// The outline with its corners' radii multiplied by `geometry`: a scaled cast member's rect keeps its shape.
    func outline(w: Double, h: Double, geometry: Double) -> CGPath
    /// How it is painted: a `draw` trims its stroke.
    var paint: Paint { get }
}

extension Outlined {
    func outline(w: Double, h: Double, geometry: Double) -> CGPath { outline(w: w, h: h) }
}

/// How a shape with an outline is painted: its fill and its stroke, read from the keys `path`, `rect` and `disc`
/// share. A fill is `color` unless `fill = false`; a stroke is `stroke`, drawn `stroke_width` wide in the shape's own
/// pixels with `cap`, `join` and `dash`, a width a number or the style's `line`, `detail` or `fine` by name. Each of the two
/// is a color or a gradient (`Fill`), and a gradient spans
/// the shape's box. Where neither would draw anything, because there is no fill, the outline is stroked in the
/// style's `ink`: an open path is usually a line, and `fill = false` asks for the outline alone. Every key left out
/// is today's drawing of a `rect` and a `disc`: their fill, and no stroke.
///
/// `edge = true` draws the outline again in the palette's `edge` color, offset and behind every shape of its group
/// (`Scene.paintEdge`): the light edge. `core` is a second, narrower line run down the stroke, `core_width` wide:
/// a tube drawn as one shape.
struct Paint {
    static let keys = ["color", "fill", "stroke", "stroke_width", "cap", "join", "dash", "edge", "core", "core_width"]
    static let width = 6.0

    let fill: Fill?
    let stroke: Fill?
    let width: Double
    let cap: CGLineCap
    let join: CGLineJoin
    let dash: [Double]
    /// Whether the outline casts the light edge behind its group.
    let edge: Bool
    /// The line run down the middle of the stroke, and its width; nil for none.
    let core: Fill?
    let coreWidth: Double
    /// The fill and the stroke resolved to their colors, which a move's paint blends from.
    let fillInk: Ink?
    let strokeInk: Ink?
    /// Under a group that stretches what is in it (a two-number scale, a flip or a skew): what takes the frame's
    /// pixels back into the space this shape's own lines are measured in, concatenated between adding the outline
    /// and stroking it, so the outline is stretched and the line is not. Nil wherever one scale and one turn carry
    /// the shape, which draws as it always has.
    var lineSpace: CGAffineTransform? = nil

    /// `color` is the fill where the scene gives none: `blue` for a `rect` or a `disc`, nil for a `path`.
    init(_ t: Table, _ env: Env, color fallback: String?) throws {
        let filled = try t.bool("fill", or: true)
        let color = try Fill.read(t, "color", env.style) ?? fallback.map { .color(try env.style.color($0)) }
        fill = filled ? color : nil
        if let s = try Fill.read(t, "stroke", env.style) {
            stroke = s
        } else {
            stroke = fill == nil ? .color(try env.style.color("ink")) : nil
        }
        width = try Paint.width(t, "stroke_width", env.style) ?? Paint.width
        switch try t.string("cap") ?? "round" {
        case "butt": cap = .butt
        case "round": cap = .round
        case "square": cap = .square
        case let other: throw LivenError("\(t.here("cap")) is butt, round or square, not `\(other)`")
        }
        switch try t.string("join") ?? "round" {
        case "miter": join = .miter
        case "round": join = .round
        case "bevel": join = .bevel
        case let other: throw LivenError("\(t.here("join")) is miter, round or bevel, not `\(other)`")
        }
        if let v = t.values["dash"] {
            let lengths = (v as? [Any])?.compactMap { Table.double($0) }
            guard let lengths, lengths.count == (v as? [Any])?.count, !lengths.isEmpty, lengths.allSatisfy({ $0 >= 0 }), lengths.contains(where: { $0 > 0 }) else {
                throw LivenError("\(t.here("dash")) is a list of lengths in pixels, dash then gap, none below 0 and not all 0")
            }
            dash = lengths
        } else {
            dash = []
        }
        edge = try t.bool("edge")
        if edge { _ = try env.style.hex("edge") }
        core = try Fill.read(t, "core", env.style)
        coreWidth = try Paint.width(t, "core_width", env.style) ?? width / 2
        if core != nil {
            guard stroke != nil else { throw LivenError("\(t.here("core")) runs down a line; give the shape a `stroke`") }
            guard coreWidth < width else { throw LivenError("\(t.here("core_width")) is \(Style.Drawing.shown(coreWidth)), not narrower than the stroke's \(Style.Drawing.shown(width)): a core is narrower than its line") }
        } else if t.has("core_width") {
            throw LivenError("\(t.here("core_width")) is the width of a `core`, and the shape has none")
        }
        fillInk = try fill.map { try Ink($0, env.style) }
        strokeInk = try stroke.map { try Ink($0, env.style) }
    }

    /// A width `key` gives in pixels: a number above 0, or `line`, `detail` or `fine`, the style's widths at the
    /// height its `[drawing]` values are drawn at.
    static func width(_ t: Table, _ key: String, _ style: Style) throws -> Double? {
        guard let v = t.values[key] else { return nil }
        switch v as? String {
        case "line": return style.drawing.line
        case "detail": return style.drawing.detail
        case "fine": return style.drawing.fine
        case .some: throw LivenError("\(t.here(key)) is a width in pixels, or `line`, `detail` or `fine`" + t.note(key))
        case nil:
            let w = try t.require(key, try t.number(key))
            guard w > 0 else { throw LivenError("\(t.here(key)) is more than 0: the stroke's width in pixels" + t.note(key)) }
            return w
        }
    }

    private init(fill: Fill?, stroke: Fill?, width: Double, cap: CGLineCap, join: CGLineJoin, dash: [Double], edge: Bool, core: Fill?, coreWidth: Double, fillInk: Ink?, strokeInk: Ink?) {
        self.fill = fill; self.stroke = stroke; self.width = width; self.cap = cap; self.join = join; self.dash = dash
        self.edge = edge; self.core = core; self.coreWidth = coreWidth
        self.fillInk = fillInk; self.strokeInk = strokeInk
    }

    /// This paint with the fill, stroke and width a move or an accent has reached in place of its own; its cap, join,
    /// dash, edge and core kept.
    func tinted(_ t: Tint) -> Paint {
        Paint(fill: t.color?.fill ?? fill, stroke: t.stroke?.fill ?? stroke, width: t.strokeWidth ?? width, cap: cap, join: join, dash: dash,
              edge: edge, core: core, coreWidth: coreWidth,
              fillInk: t.color ?? fillInk, strokeInk: t.stroke ?? strokeInk)
    }

    /// This paint with every line `k` times as wide: its stroke, its core and its dash. A factor of 1 is this paint
    /// itself, untouched, which keeps every drawing that does not ask for one as it was.
    func lined(_ k: Double) -> Paint {
        guard k != 1 else { return self }
        return Paint(fill: fill, stroke: stroke, width: width * k, cap: cap, join: join, dash: dash.map { $0 * k },
                     edge: edge, core: core, coreWidth: coreWidth * k, fillInk: fillInk, strokeInk: strokeInk)
    }

    /// The paint a shape draws with in the frame `f`: the paint a move or an accent has reached, or its own, with
    /// its lines at the frame's line factor.
    func at(_ f: ShapeFrame) -> Paint {
        var paint = (f.tint.map(tinted) ?? self).lined(f.lines)
        paint.lineSpace = f.lineSpace
        return paint
    }

    /// How far past its outline this paint can draw: nothing without a stroke, else half the stroke's width, a
    /// square cap's corner, or a miter's point at Core Graphics' limit of 10.
    var reach: Double {
        guard stroke != nil else { return 0 }
        return (join == .miter ? width * 5 : width * 0.75) * (lineSpace.map(Paint.stretch) ?? 1)
    }

    /// The most a transform lengthens anything: the larger of its two singular values.
    static func stretch(_ m: CGAffineTransform) -> Double {
        let a = Double(m.a), b = Double(m.b), c = Double(m.c), d = Double(m.d)
        let s = a * a + b * b + c * c + d * d, det = a * d - b * c
        return ((s + (max(0, s * s - 4 * det * det)).squareRoot()) / 2).squareRoot()
    }

    /// Fills `path` by `rule`, where the shape has a fill. A gradient spans the box `w` by `h` about the origin.
    func fill(_ ctx: CGContext, _ path: CGPath, rule: CGPathFillRule = .winding, w: Double, h: Double) {
        guard let fill else { return }
        ctx.addPath(path)
        fill.fillAdded(ctx, rule: rule, w: w, h: h)
    }

    /// Strokes `path`, where the shape has a stroke. The path is already in the frame's pixels, so the width is too.
    /// A gradient stroke is the stroke's own outline filled with the gradient across the box `w` by `h`. `drawn` is
    /// the share of the outline's length a `draw` has revealed, from its start: 1, the whole, draws it untouched.
    /// A core is run down the same part of the outline after it, with the same cap, join and dash.
    func stroke(_ ctx: CGContext, _ path: CGPath, w: Double, h: Double, drawn: Double = 1) {
        // A width a formula has held to 0 draws nothing, where Core Graphics would draw its thinnest line.
        guard let stroke, width > 0 else { return }
        var path = path
        if drawn < 1 {
            guard let part = PathMeasure(path).trimmed(to: drawn) else { return }
            path = part
        }
        line(ctx, path, stroke, width: width, w: w, h: h)
        if let core { line(ctx, path, core, width: coreWidth, w: w, h: h) }
    }

    /// One line down `path`, `width` wide, in `ink`, with this paint's cap, join and dash.
    private func line(_ ctx: CGContext, _ path: CGPath, _ ink: Fill, width: Double, w: Double, h: Double) {
        ctx.saveGState()
        ctx.addPath(path)
        // The outline is in the context now, placed by the whole transform; the line is measured in the shape's own.
        if let lineSpace { ctx.concatenate(lineSpace) }
        ctx.setLineWidth(width)
        ctx.setLineCap(cap)
        ctx.setLineJoin(join)
        if !dash.isEmpty { ctx.setLineDash(phase: 0, lengths: dash.map { CGFloat($0) }) }
        switch ink {
        case .color(let c):
            ctx.setStrokeColor(c)
            ctx.strokePath()
        case .gradient:
            ctx.replacePathWithStrokedPath()
            // The gradient spans the shape's box, in the space the shape is drawn in.
            if let lineSpace { ctx.concatenate(lineSpace.inverted()) }
            ink.fillAdded(ctx, rule: .winding, w: w, h: h)
        }
        ctx.restoreGState()
    }
}
