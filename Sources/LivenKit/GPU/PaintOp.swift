import CoreGraphics

/// How a line is stroked: what Core Graphics is told before it strokes a path.
public struct StrokeStyle: Hashable {
    public var width: Double
    public var cap: CGLineCap
    public var join: CGLineJoin
    /// 10 is Core Graphics' own.
    public var miterLimit: Double
    /// The lengths of a dash's marks and gaps in turn, from the path's start; empty for a whole line.
    public var dash: [Double]

    public init(width: Double, cap: CGLineCap = .butt, join: CGLineJoin = .miter, miterLimit: Double = 10, dash: [Double] = []) {
        self.width = width
        self.cap = cap
        self.join = join
        self.miterLimit = miterLimit
        self.dash = dash
    }
}

/// A shadow in the picture's pixels: it does not follow the transform of the thing that casts it.
public struct PaintShadow: Hashable {
    public var dx: Double, dy: Double
    public var blur: Double
    /// Premultiplied, sRGB-encoded.
    public var color: SIMD4<Float>

    public init(dx: Double, dy: Double, blur: Double, color: SIMD4<Float>) {
        self.dx = dx
        self.dy = dy
        self.blur = blur
        self.color = color
    }
}

/// One mark a shape makes, as data: what `Shape.draw` tells Core Graphics, said so that any painter can make it.
/// Paths are in the shape's own space, about its origin with y down, exactly where `draw` would add them. An
/// operation never carries time: a trimmed stroke is trimmed, and a bent outline bent, before it is made.
public enum PaintOp {
    /// `path` filled by `rule` in `ink`; a gradient spans `box` about the origin.
    case fill(CGPath, rule: CGPathFillRule, ink: Fill, box: CGSize)
    /// `path` stroked in `ink`. `lineSpace`, where given, is `Paint.lineSpace`: the outline is stretched by the
    /// group and the line is not.
    case stroke(CGPath, StrokeStyle, ink: Fill, box: CGSize, lineSpace: CGAffineTransform?)
    /// `image` drawn into `rect` the right way up; with `tint`, the color wherever the image has alpha.
    case image(CGImage, in: CGRect, tint: CGColor?, opacity: Double)
    /// Everything up to the matching `endClip` is drawn only inside `path`.
    case beginClip(CGPath, rule: CGPathFillRule)
    case endClip
    /// Everything up to the matching `endLayer` is flattened, then drawn at `opacity` over its own shadow.
    case beginLayer(opacity: Double, shadow: PaintShadow?)
    case endLayer
}

extension PaintOp {
    /// The paint a fill or a stroke is made in; nil for every other operation.
    var ink: Fill? {
        switch self {
        case let .fill(_, _, ink, _): ink
        case let .stroke(_, _, ink, _, _): ink
        default: nil
        }
    }
}

extension Paint {
    /// What `fill` paints: `path` filled by `rule`, where the shape has a fill. A gradient spans the box `w` by `h`
    /// about the origin.
    func fillOps(_ path: CGPath, rule: CGPathFillRule = .winding, w: Double, h: Double) -> [PaintOp] {
        guard let fill else { return [] }
        return [.fill(path, rule: rule, ink: fill, box: CGSize(width: w, height: h))]
    }

    /// What `stroke` paints: the line down `path` as far as `drawn` has revealed it, then the core down the same
    /// part, each with this paint's cap, join and dash and measured in `lineSpace`. Nothing for no stroke, and for
    /// a width a formula has held to 0.
    func strokeOps(_ path: CGPath, w: Double, h: Double, drawn: Double = 1) -> [PaintOp] {
        guard let stroke, width > 0 else { return [] }
        var path = path
        if drawn < 1 {
            guard let part = PathMeasure(path).trimmed(to: drawn) else { return [] }
            path = part
        }
        let box = CGSize(width: w, height: h)
        var ops: [PaintOp] = [.stroke(path, StrokeStyle(width: width, cap: cap, join: join, dash: dash), ink: stroke, box: box, lineSpace: lineSpace)]
        if let core {
            ops.append(.stroke(path, StrokeStyle(width: coreWidth, cap: cap, join: join, dash: dash), ink: core, box: box, lineSpace: lineSpace))
        }
        return ops
    }

    /// An outlined shape's marks: its fill, then its stroke.
    func ops(_ path: CGPath, rule: CGPathFillRule = .winding, _ f: ShapeFrame) -> [PaintOp] {
        fillOps(path, rule: rule, w: f.w, h: f.h) + strokeOps(path, w: f.w, h: f.h, drawn: f.drawn)
    }
}
