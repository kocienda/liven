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
    /// Whether, seen through a camera, the line is cut in its plane and narrows as the plane turns from the eye.
    /// A line that does not is widened on the picture from its middle line, so it keeps its width however its
    /// plane is turned. A flat picture cuts every line in its plane.
    public var narrows: Bool

    public init(width: Double, cap: CGLineCap = .butt, join: CGLineJoin = .miter, miterLimit: Double = 10, dash: [Double] = [], narrows: Bool = false) {
        self.width = width
        self.cap = cap
        self.join = join
        self.miterLimit = miterLimit
        self.dash = dash
        self.narrows = narrows
    }
}

/// A shadow in the picture's pixels: it does not follow the transform of the thing that casts it.
public struct PaintShadow: Hashable {
    public var dx: Double, dy: Double
    public var blur: Double
    /// Premultiplied, sRGB-encoded.
    public var color: SIMD4<Float>
    /// Whether it is light rather than shade, a glow: painted onto the picture as it is cast, and never counted by
    /// the rule that a shadow darkens a pixel once.
    public var light: Bool

    public init(dx: Double, dy: Double, blur: Double, color: SIMD4<Float>, light: Bool = false) {
        self.dx = dx
        self.dy = dy
        self.blur = blur
        self.color = color
        self.light = light
    }
}

/// One mark a shape makes, as data, which the GPU painter paints. Paths are in the shape's own space, about its
/// origin with y down. An
/// operation never carries time: a trimmed stroke is trimmed, and a bent outline bent, before it is made.
public enum PaintOp {
    /// `path` filled by `rule` in `ink`; a gradient spans `box` about the origin.
    case fill(CGPath, rule: CGPathFillRule, ink: Fill, box: CGSize)
    /// `path` stroked in `ink`. `lineSpace`, where given, takes the frame's pixels back into the space the line is
    /// measured in: the outline is stretched by what holds it and the line is not.
    case stroke(CGPath, StrokeStyle, ink: Fill, box: CGSize, lineSpace: CGAffineTransform?)
    /// `image` drawn into `rect` the right way up; with `tint`, the color wherever the image has alpha.
    case image(CGImage, in: CGRect, tint: CGColor?, opacity: Double)
    /// Everything up to the matching `endClip` is drawn only inside `path`.
    case beginClip(CGPath, rule: CGPathFillRule)
    case endClip
    /// Everything up to the matching `endLayer` is flattened, then drawn at `opacity` over its own shadow.
    case beginLayer(opacity: Double, shadow: PaintShadow?)
    case endLayer
    /// A surface in depth, its triangles in its own space set down by the item's place, painted as `paint` says,
    /// writing its depth as it paints so it hides its own far side and what stands behind it.
    case surface(SurfaceMesh, SurfacePaint)
}

extension PaintOp {
    /// The paint a fill or a stroke is made in; nil for every other operation.
    package var ink: Fill? {
        switch self {
        case let .fill(_, _, ink, _): ink
        case let .stroke(_, _, ink, _, _): ink
        default: nil
        }
    }
}

