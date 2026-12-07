import CoreGraphics
import Foundation

/// The whole affine transform of a thing: where it stands, its tilt, its skew, a true scale on each axis and the
/// point of its box all of these act about. Each is a number of the pose and blends alone; a matrix is built from
/// them only to draw, and only where a pose is off its defaults, so a scene that names none of them keeps today's
/// arithmetic to the bit.
extension Scene {
    /// The point of a shape's box that its `at` places and that its tilt, scale and skew act about.
    enum Pivot: Equatable {
        /// One of the nine named points: shares of the box from its center, each -0.5, 0 or 0.5 (y grows down).
        case named(String, Double, Double)
        /// Pixels from the box's center, whatever its size.
        case offset(Double, Double)

        /// Where it is in a box `w` by `h`, in px from the box's center.
        func resolve(w: Double, h: Double) -> (x: Double, y: Double) {
            switch self {
            case .named(_, let ux, let uy): return (ux * w, uy * h)
            case .offset(let dx, let dy): return (dx, dy)
            }
        }
    }

    static let pivots: [(String, Double, Double)] = [
        ("center", 0, 0), ("top-left", -0.5, -0.5), ("top", 0, -0.5), ("top-right", 0.5, -0.5), ("left", -0.5, 0),
        ("right", 0.5, 0), ("bottom-left", -0.5, 0.5), ("bottom", 0, 0.5), ("bottom-right", 0.5, 0.5),
    ]

    /// The nine named pivots, `center` first, for an editor to offer.
    public static var pivotNames: [String] { pivots.map(\.0) }

    /// Where a `pivot` value, as a file writes it, stands in a box `w` by `h`, in px from the box's center: zero for
    /// none and for a value that is no pivot.
    public static func pivotPoint(_ value: Any?, w: Double, h: Double) -> CGPoint {
        guard let value, let p = try? pivot(Table(["pivot": value], path: "")) else { return .zero }
        let r = p.resolve(w: w, h: h)
        return CGPoint(x: r.x, y: r.y)
    }

    /// A shape's `pivot`; nil where it gives none, and nil for `"center"`, which is no pivot at all.
    static func pivot(_ t: Table) throws -> Pivot? {
        guard let v = t.values["pivot"] else { return nil }
        let refusal = LivenError("\(t.here("pivot")) is one of \(pivots.map(\.0).joined(separator: ", ")), or [dx, dy] in px from the box's center")
        if let name = v as? String {
            guard let p = pivots.first(where: { $0.0 == name }) else { throw refusal }
            return p.0 == "center" ? nil : .named(p.0, p.1, p.2)
        }
        guard let list = v as? [Any], list.count == 2, let dx = Table.double(list[0]), let dy = Table.double(list[1]) else { throw refusal }
        return dx == 0 && dy == 0 ? nil : .offset(dx, dy)
    }

    /// The ways a plane's `faces` may be named, each a direction in depth: x right, y up, z toward the viewer.
    static let facings: [(String, SIMD3<Double>)] = [("front", [0, 0, 1]), ("up", [0, 1, 0]), ("down", [0, -1, 0]), ("left", [-1, 0, 0]), ("right", [1, 0, 0])]

    /// The way a plane faces, unit, as `key` writes it: a shape's `faces`, which sets its tone, or a thing's
    /// `plane`, which stands it in the world. Nil where the table gives none.
    static func faces(_ t: Table, key: String = "faces") throws -> SIMD3<Double>? {
        guard let v = t.values[key] else { return nil }
        let refusal = LivenError("\(t.here(key)) is the way a plane faces: one of \(facings.map(\.0).joined(separator: ", ")), or [x, y, z], not all 0")
        if let name = v as? String {
            guard let f = facings.first(where: { $0.0 == name }) else { throw refusal }
            return f.1
        }
        guard let k = try? t.numbers(key, count: [3]), k.contains(where: { $0 != 0 }) else { throw refusal }
        return SceneLight.unit(SIMD3(k[0], k[1], k[2]))
    }

    /// A table's `skew`, `[x, y]` in degrees, each between -90 and 90; nil where it gives none.
    static func skew(_ t: Table) throws -> [Double]? {
        guard t.has("skew") else { return nil }
        let refusal = LivenError("\(t.here("skew")) is [x, y] in degrees, each between -90 and 90")
        guard let k = try? t.numbers("skew", count: [2]) else { throw refusal }
        guard k.allSatisfy({ $0 > -90 && $0 < 90 }) else { throw refusal }
        return k
    }

    /// A `scale` of one number, which means what it always has, or of two: a true scale of each axis alone, where a
    /// negative number flips. A shape's one number re-lays its box, so a flip there is refused.
    static func scale(_ t: Table, group: Bool) throws -> (one: Double?, two: [Double]?) {
        guard let v = t.values["scale"] else { return (nil, nil) }
        if v is [Any] { return (nil, try t.numbers("scale", count: [2])) }
        let one = try t.number("scale")
        if !group, let one, one < 0 { throw LivenError("\(t.here("scale")): a flip is two numbers: `scale = [-1, 1]`") }
        return (one, nil)
    }

    /// `T(x, y) · R(tilt) · K(skew) · S · T(-pivot)`: what takes a point of the thing's box, about its center, into
    /// the space it is written in. `S` is a shape's true scale `sx`, `sy`, and a group's own scale `w`, `h`.
    static func placement(_ p: Pose, group: Bool) -> CGAffineTransform {
        let rad = Double.pi / 180
        let shear = CGAffineTransform(a: 1, b: tan(p.skewY * rad), c: tan(p.skewX * rad), d: 1, tx: 0, ty: 0)
        return CGAffineTransform(translationX: -p.px, y: -p.py)
            .concatenating(group ? CGAffineTransform(scaleX: p.w, y: p.h) : CGAffineTransform(scaleX: p.sx, y: p.sy))
            .concatenating(shear)
            .concatenating(CGAffineTransform(rotationAngle: p.tilt * rad))
            .concatenating(CGAffineTransform(translationX: p.x, y: p.y))
    }

    /// True for a group's pose that maps its children by one scale and one turn: what today's arithmetic covers.
    static func similarity(_ g: Pose) -> Bool {
        g.matrix == nil && g.w == g.h && g.w >= 0 && g.skewX == 0 && g.skewY == 0
    }

    /// The direction `degrees` taken through the linear part of `m`, in degrees.
    static func turned(_ degrees: Double, through m: CGAffineTransform) -> Double {
        let r = degrees * .pi / 180
        let v = CGPoint(x: cos(r), y: sin(r)).applying(CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d, tx: 0, ty: 0))
        return atan2(Double(v.y), Double(v.x)) * 180 / .pi
    }
}

extension Scene.Pose {
    /// No matrix, and none of its own true scale, skew or pivot: drawn and outlined by today's translate and turn.
    var isPlain: Bool { matrix == nil && sx == 1 && sy == 1 && skewX == 0 && skewY == 0 && px == 0 && py == 0 }

    /// What takes a point of its box, about its center, into the frame.
    func frameMatrix(group: Bool) -> CGAffineTransform { matrix ?? Scene.placement(self, group: group) }
}
