import CoreGraphics
import simd

/// A transform in depth, a 4 by 4 matrix that takes a column: `a * b` does `b` first, then `a`. A flat affine has
/// its place in it, in x and y with z left alone.
public struct Transform3: Equatable, Sendable {
    public var matrix: simd_double4x4

    public init(_ matrix: simd_double4x4) { self.matrix = matrix }

    public static let identity = Transform3(matrix_identity_double4x4)

    /// A move by `d`.
    public static func move(_ d: Direction3) -> Transform3 {
        var m = matrix_identity_double4x4
        m.columns.3 = SIMD4(d.vector, 1)
        return Transform3(m)
    }

    /// A scale about the origin, by a factor along each axis.
    public static func scale(_ x: Double, _ y: Double, _ z: Double = 1) -> Transform3 {
        Transform3(simd_double4x4(diagonal: SIMD4(x, y, z, 1)))
    }

    public static func scale(_ k: Double) -> Transform3 { scale(k, k, k) }

    /// A turn about the origin.
    public static func turn(_ turn: Turn3) -> Transform3 { Transform3(simd_double4x4(turn.quaternion)) }

    /// A turn and then a move: where a thing stands and which way it faces.
    public init(turn: Turn3 = .none, move: Direction3 = .zero) {
        var m = simd_double4x4(turn.quaternion)
        m.columns.3 = SIMD4(move.vector, 1)
        matrix = m
    }

    /// A flat affine in depth: x and y as the affine has them, z as it was.
    public init(_ affine: CGAffineTransform) {
        matrix = simd_double4x4(columns: (
            SIMD4(Double(affine.a), Double(affine.b), 0, 0),
            SIMD4(Double(affine.c), Double(affine.d), 0, 0),
            SIMD4(0, 0, 1, 0),
            SIMD4(Double(affine.tx), Double(affine.ty), 0, 1)
        ))
    }

    /// The flat affine this is, where it is one: it leaves z alone, mixes z into neither x nor y, and has no
    /// perspective. Nil for anything else, a turn out of the plane or a lens among them. Each entry that says so
    /// is held to `affineTolerance`, since a turn about z made from a quaternion is a rounding off 1 there.
    public var affine: CGAffineTransform? {
        let c = matrix.columns
        let rest = [c.0.z, c.0.w, c.1.z, c.1.w, c.2.x, c.2.y, c.2.z - 1, c.2.w, c.3.z, c.3.w - 1]
        guard rest.allSatisfy({ abs($0) <= Transform3.affineTolerance }) else { return nil }
        return CGAffineTransform(a: c.0.x, b: c.0.y, c: c.1.x, d: c.1.y, tx: c.3.x, ty: c.3.y)
    }

    /// How far from exactly flat a transform may be and still read back as an affine.
    public static let affineTolerance = 1e-12

    /// The plane seen straight on: x and y of the first, second and fourth columns, z and perspective dropped.
    /// Equal to `affine` wherever that is not nil, and the orthographic picture of anything else.
    public var flattened: CGAffineTransform {
        let c = matrix.columns
        return CGAffineTransform(a: c.0.x, b: c.0.y, c: c.1.x, d: c.1.y, tx: c.3.x, ty: c.3.y)
    }

    /// A flat frame `height` tall laid in the world: x kept, y turned up from the frame's top-down, z kept.
    public static func frame(height: Double) -> Transform3 {
        Transform3(simd_double4x4(columns: (
            SIMD4(1, 0, 0, 0),
            SIMD4(0, -1, 0, 0),
            SIMD4(0, 0, 1, 0),
            SIMD4(0, height, 0, 1)
        )))
    }

    /// The most a unit length in the plane z = 0 is stretched: the larger singular value of the 3 by 2 matrix of
    /// the first two columns' x, y and z.
    public var planeStretch: Double {
        let c = matrix.columns
        let u = SIMD3(c.0.x, c.0.y, c.0.z), v = SIMD3(c.1.x, c.1.y, c.1.z)
        // The eigenvalues of the 2 by 2 Gram matrix are the squared singular values.
        let a = simd_dot(u, u), b = simd_dot(u, v), d = simd_dot(v, v)
        let mean = (a + d) / 2, spread = ((a - d) * (a - d) / 4 + b * b).squareRoot()
        return (mean + spread).squareRoot()
    }

    public static func * (a: Transform3, b: Transform3) -> Transform3 { Transform3(a.matrix * b.matrix) }

    /// The transform that undoes this one; nil where it flattens something and so cannot be undone.
    public var inverse: Transform3? {
        let det = matrix.determinant
        guard det != 0, det.isFinite else { return nil }
        return Transform3(matrix.inverse)
    }

    /// `p` in homogeneous coordinates, before any division: what a lens gives as clip coordinates.
    public func homogeneous(_ p: Point3) -> SIMD4<Double> { matrix * SIMD4(p.vector, 1) }

    /// `p` transformed, divided through by its `w` where a lens has set one. Nil for a point the division cannot
    /// place, one in the plane of a perspective lens's eye.
    public func applied(to p: Point3) -> Point3? {
        let h = homogeneous(p)
        guard h.w != 0 else { return nil }
        return Point3(h.x / h.w, h.y / h.w, h.z / h.w)
    }

    /// `p` transformed by a transform with no perspective, where `w` stays 1 and there is nothing to divide by.
    public func moved(_ p: Point3) -> Point3 {
        let h = homogeneous(p)
        return Point3(h.x, h.y, h.z)
    }

    /// `d` transformed: turned and scaled, never moved.
    public func applied(to d: Direction3) -> Direction3 {
        let h = matrix * SIMD4(d.vector, 0)
        return Direction3(h.x, h.y, h.z)
    }
}
