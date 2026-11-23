import CoreGraphics

/// A shape whose outline other things read: what a stroke follows, and what a clip, a boolean, a move `along` it, a
/// `draw` and the guides all take. The outline is about the shape's origin when it is `w` by `h`, in the top-down
/// space a shape draws in.
protocol Outlined {
    func outline(w: Double, h: Double) -> CGPath
    /// How it is painted: a `draw` trims its stroke.
    var paint: Paint { get }
}

/// How a shape with an outline is painted: its fill and its stroke, read from the keys `path`, `rect` and `disc`
/// share. A fill is `color` unless `fill = false`; a stroke is `stroke`, drawn `stroke_width` wide in the shape's own
/// pixels with `cap`, `join` and `dash`. Each of the two is a colour or a gradient (`Fill`), and a gradient spans
/// the shape's box. Where neither would draw anything, because there is no fill, the outline is stroked in the
/// style's `ink`: an open path is usually a line, and `fill = false` asks for the outline alone. Every key left out
/// is today's drawing of a `rect` and a `disc`: their fill, and no stroke.
struct Paint {
    static let keys = ["color", "fill", "stroke", "stroke_width", "cap", "join", "dash"]
    static let width = 6.0

    let fill: Fill?
    let stroke: Fill?
    let width: Double
    let cap: CGLineCap
    let join: CGLineJoin
    let dash: [Double]
    /// The fill and the stroke resolved to their colours, which a move's paint blends from.
    let fillInk: Ink?
    let strokeInk: Ink?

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
        width = try t.number("stroke_width", or: Paint.width)
        guard width > 0 else { throw LivenError("\(t.here("stroke_width")) is more than 0: the stroke's width in pixels") }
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
        fillInk = try fill.map { try Ink($0, env.style) }
        strokeInk = try stroke.map { try Ink($0, env.style) }
    }

    private init(fill: Fill?, stroke: Fill?, width: Double, cap: CGLineCap, join: CGLineJoin, dash: [Double], fillInk: Ink?, strokeInk: Ink?) {
        self.fill = fill; self.stroke = stroke; self.width = width; self.cap = cap; self.join = join; self.dash = dash
        self.fillInk = fillInk; self.strokeInk = strokeInk
    }

    /// This paint with the fill, stroke and width a move or an accent has reached in place of its own; its cap, join
    /// and dash kept.
    func tinted(_ t: Tint) -> Paint {
        Paint(fill: t.color?.fill ?? fill, stroke: t.stroke?.fill ?? stroke, width: t.strokeWidth ?? width, cap: cap, join: join, dash: dash,
              fillInk: t.color ?? fillInk, strokeInk: t.stroke ?? strokeInk)
    }

    /// How far past its outline this paint can draw: nothing without a stroke, else half the stroke's width, a
    /// square cap's corner, or a mitre's point at Core Graphics' limit of 10.
    var reach: Double {
        guard stroke != nil else { return 0 }
        return join == .miter ? width * 5 : width * 0.75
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
    func stroke(_ ctx: CGContext, _ path: CGPath, w: Double, h: Double, drawn: Double = 1) {
        guard let stroke else { return }
        var path = path
        if drawn < 1 {
            guard let part = PathMeasure(path).trimmed(to: drawn) else { return }
            path = part
        }
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setLineWidth(width)
        ctx.setLineCap(cap)
        ctx.setLineJoin(join)
        if !dash.isEmpty { ctx.setLineDash(phase: 0, lengths: dash.map { CGFloat($0) }) }
        switch stroke {
        case .color(let c):
            ctx.setStrokeColor(c)
            ctx.strokePath()
        case .gradient:
            ctx.replacePathWithStrokedPath()
            stroke.fillAdded(ctx, rule: .winding, w: w, h: h)
        }
        ctx.restoreGState()
    }
}
