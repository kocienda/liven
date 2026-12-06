import simd

/// A turn in depth, kept as a unit quaternion. A positive angle is counter-clockwise seen from the tip of its axis,
/// so a quarter turn about `near` takes `right` to `up`.
public struct Turn3: Equatable, Sendable {
    public var quaternion: simd_quatd

    /// `quaternion` is taken as given; it is made unit length, and one of no length is no turn.
    public init(_ quaternion: simd_quatd) {
        let n = simd_length(quaternion)
        self.quaternion = n > 0 && n.isFinite ? simd_quatd(vector: quaternion.vector / n) : simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
    }

    /// A turn of `angle` radians about `axis`; no turn where the axis has no length.
    public init(about axis: Direction3, by angle: Double) {
        guard let unit = axis.unit else { self = .none; return }
        quaternion = simd_quatd(angle: angle, axis: unit.vector)
    }

    /// The shortest turn that takes the way of `a` to the way of `b`; no turn where either has no length. For two
    /// opposite ways it is a half turn about some axis square to them.
    public init(from a: Direction3, to b: Direction3) {
        guard let ua = a.unit, let ub = b.unit else { self = .none; return }
        if ua.dot(ub) < -1 + 1e-12 {
            // Opposite: any axis square to `a` serves. Cross with whichever axis `a` leans on least.
            let least = abs(ua.x) <= abs(ua.y) && abs(ua.x) <= abs(ua.z) ? Direction3.right : (abs(ua.y) <= abs(ua.z) ? Direction3.up : Direction3.near)
            self.init(about: ua.cross(least), by: .pi)
        } else {
            self.init(simd_quatd(from: ua.vector, to: ub.vector))
        }
    }

    public static let none = Turn3(simd_quatd(ix: 0, iy: 0, iz: 0, r: 1))

    /// A turn about the x axis: a positive one tips `up` toward the viewer.
    public static func x(_ angle: Double) -> Turn3 { Turn3(about: .right, by: angle) }
    /// A turn about the y axis: a positive one swings `near` to the right.
    public static func y(_ angle: Double) -> Turn3 { Turn3(about: .up, by: angle) }
    /// A turn about the z axis: a positive one swings `right` up, counter-clockwise on the frame.
    public static func z(_ angle: Double) -> Turn3 { Turn3(about: .near, by: angle) }

    /// The turn's angle, 0 to π, and the axis it is about; `near` for no turn.
    public var angle: Double {
        let q = canonical
        return 2 * atan2(simd_length(q.imag), q.real)
    }

    public var axis: Direction3 {
        let q = canonical
        return Direction3(q.imag).unit ?? .near
    }

    /// The same turn with its real part not negative, so the angle read from it is the short way round.
    private var canonical: simd_quatd { quaternion.real < 0 ? simd_quatd(vector: -quaternion.vector) : quaternion }

    /// The turn that undoes this one.
    public var inverse: Turn3 { Turn3(quaternion.conjugate) }

    /// Both turns as one: `b` first, then `a`, as matrices multiply.
    public static func * (a: Turn3, b: Turn3) -> Turn3 { Turn3(a.quaternion * b.quaternion) }

    public func turned(_ d: Direction3) -> Direction3 { Direction3(simd_act(quaternion, d.vector)) }

    /// `p` carried round the origin.
    public func turned(_ p: Point3) -> Point3 { Point3(simd_act(quaternion, p.vector)) }

    /// The turn `t` of the way from this one to `other`, the short way round at an even speed.
    public func mixed(with other: Turn3, by t: Double) -> Turn3 { Turn3(simd_slerp(quaternion, other.quaternion, t)) }

    /// Whether the two turn everything the same way within `tolerance`: a quaternion and its negative are one turn.
    public func isSame(as other: Turn3, tolerance: Double = 1e-12) -> Bool {
        abs(abs(simd_dot(quaternion, other.quaternion)) - 1) <= tolerance
    }
}
