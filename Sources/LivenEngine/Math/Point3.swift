import simd

// The world's axes: x right, y up, z toward the viewer. The space is right-handed, so x crossed with y is z, and a
// positive turn is counter-clockwise seen from its axis's tip. Everything in `Math/` is in these axes, in `Double`.

/// A place in depth.
public struct Point3: Equatable, Hashable, Sendable {
    public var vector: SIMD3<Double>

    public init(_ vector: SIMD3<Double>) { self.vector = vector }
    public init(_ x: Double, _ y: Double, _ z: Double = 0) { vector = SIMD3(x, y, z) }

    public var x: Double { get { vector.x } set { vector.x = newValue } }
    public var y: Double { get { vector.y } set { vector.y = newValue } }
    public var z: Double { get { vector.z } set { vector.z = newValue } }

    public static let origin = Point3(0, 0, 0)

    /// The way from `b` to `a`.
    public static func - (a: Point3, b: Point3) -> Direction3 { Direction3(a.vector - b.vector) }
    public static func + (p: Point3, d: Direction3) -> Point3 { Point3(p.vector + d.vector) }
    public static func - (p: Point3, d: Direction3) -> Point3 { Point3(p.vector - d.vector) }
    public static func += (p: inout Point3, d: Direction3) { p.vector += d.vector }
    public static func -= (p: inout Point3, d: Direction3) { p.vector -= d.vector }

    public func distance(to other: Point3) -> Double { simd_distance(vector, other.vector) }

    /// The point `t` of the way from this one to `other`: this one at 0, `other` at 1.
    public func mixed(with other: Point3, by t: Double) -> Point3 { Point3(simd_mix(vector, other.vector, SIMD3(repeating: t))) }
}

/// A way and a length in depth: what lies between two points. It has no place, so a transform's move leaves it be.
public struct Direction3: Equatable, Hashable, Sendable {
    public var vector: SIMD3<Double>

    public init(_ vector: SIMD3<Double>) { self.vector = vector }
    public init(_ x: Double, _ y: Double, _ z: Double = 0) { vector = SIMD3(x, y, z) }

    public var x: Double { get { vector.x } set { vector.x = newValue } }
    public var y: Double { get { vector.y } set { vector.y = newValue } }
    public var z: Double { get { vector.z } set { vector.z = newValue } }

    public static let zero = Direction3(0, 0, 0)
    /// To the right.
    public static let right = Direction3(1, 0, 0)
    /// Up.
    public static let up = Direction3(0, 1, 0)
    /// Toward the viewer.
    public static let near = Direction3(0, 0, 1)

    public static func + (a: Direction3, b: Direction3) -> Direction3 { Direction3(a.vector + b.vector) }
    public static func - (a: Direction3, b: Direction3) -> Direction3 { Direction3(a.vector - b.vector) }
    public static prefix func - (a: Direction3) -> Direction3 { Direction3(-a.vector) }
    public static func * (a: Direction3, k: Double) -> Direction3 { Direction3(a.vector * k) }
    public static func * (k: Double, a: Direction3) -> Direction3 { Direction3(a.vector * k) }
    public static func / (a: Direction3, k: Double) -> Direction3 { Direction3(a.vector / k) }

    public var length: Double { simd_length(vector) }

    /// The same way at length 1; nil for a direction of no length, which points nowhere.
    public var unit: Direction3? {
        let n = simd_length(vector)
        return n > 0 && n.isFinite ? Direction3(vector / n) : nil
    }

    public func dot(_ other: Direction3) -> Double { simd_dot(vector, other.vector) }

    /// The direction square to both, by the right hand: `right.cross(up)` is `near`.
    public func cross(_ other: Direction3) -> Direction3 { Direction3(simd_cross(vector, other.vector)) }

    /// The angle between the two, 0 to π; 0 where either has no length.
    public func angle(to other: Direction3) -> Double {
        guard let a = unit, let b = other.unit else { return 0 }
        return atan2(a.cross(b).length, a.dot(b))
    }
}
