import simd

/// A plane: every point `p` with `normal · p == offset`. The normal has length 1 and points to the plane's front.
public struct Plane: Equatable, Sendable {
    public var normal: Direction3
    public var offset: Double

    /// The plane through `point` facing along `normal`; nil for a normal of no length.
    public init?(through point: Point3, normal: Direction3) {
        guard let unit = normal.unit else { return nil }
        self.normal = unit
        offset = simd_dot(unit.vector, point.vector)
    }

    /// The plane through three points, facing the side they run counter-clockwise seen from; nil where they lie
    /// on one line.
    public init?(through a: Point3, _ b: Point3, _ c: Point3) {
        self.init(through: a, normal: (b - a).cross(c - a))
    }

    /// How far `p` is in front of the plane; negative behind it.
    public func distance(to p: Point3) -> Double { simd_dot(normal.vector, p.vector) - offset }

    /// The point of the plane nearest `p`.
    public func nearest(to p: Point3) -> Point3 { p - normal * distance(to: p) }
}

/// A ray: from `origin` along `direction`, which has length 1, so a distance along it is a distance in the world.
public struct Ray: Equatable, Sendable {
    public var origin: Point3
    public var direction: Direction3

    /// Nil for a direction of no length.
    public init?(from origin: Point3, along direction: Direction3) {
        guard let unit = direction.unit else { return nil }
        self.origin = origin
        self.direction = unit
    }

    /// The point `distance` along the ray.
    public func point(at distance: Double) -> Point3 { origin + direction * distance }

    /// How far along the ray it meets `plane`, from either side; nil where it runs beside the plane or the plane
    /// is behind it.
    public func distance(to plane: Plane) -> Double? {
        let along = direction.dot(plane.normal)
        guard abs(along) > 1e-12 else { return nil }
        let t = -plane.distance(to: origin) / along
        return t >= 0 ? t : nil
    }

    public func meeting(_ plane: Plane) -> Point3? { distance(to: plane).map(point(at:)) }

    /// The stretch of the ray inside `box`, as distances along it, from where it enters (0 for a ray that starts
    /// inside) to where it leaves; nil where it misses.
    public func span(in box: Box3) -> ClosedRange<Double>? {
        var enter = 0.0
        var leave = Double.infinity
        for axis in 0..<3 {
            let o = origin.vector[axis], d = direction.vector[axis]
            let lo = box.min.vector[axis], hi = box.max.vector[axis]
            if d == 0 {
                // Running beside this pair of faces: inside them for good or never.
                if o < lo || o > hi { return nil }
                continue
            }
            let a = (lo - o) / d, b = (hi - o) / d
            enter = Swift.max(enter, Swift.min(a, b))
            leave = Swift.min(leave, Swift.max(a, b))
            if enter > leave { return nil }
        }
        return enter...leave
    }
}

/// A box with its sides along the axes, from its least corner to its greatest.
public struct Box3: Equatable, Sendable {
    public var min: Point3
    public var max: Point3

    /// The box between two corners, whichever way round they are given.
    public init(_ a: Point3, _ b: Point3) {
        min = Point3(simd_min(a.vector, b.vector))
        max = Point3(simd_max(a.vector, b.vector))
    }

    /// The least box holding every point; nil for none.
    public init?(holding points: some Sequence<Point3>) {
        var it = points.makeIterator()
        guard let first = it.next() else { return nil }
        var lo = first.vector, hi = first.vector
        while let p = it.next() {
            lo = simd_min(lo, p.vector)
            hi = simd_max(hi, p.vector)
        }
        min = Point3(lo)
        max = Point3(hi)
    }

    public var center: Point3 { min.mixed(with: max, by: 0.5) }
    public var size: Direction3 { max - min }

    /// The eight corners, x fastest and z slowest from the least corner.
    public var corners: [Point3] {
        (0..<8).map { i in
            Point3(i & 1 == 0 ? min.x : max.x, i & 2 == 0 ? min.y : max.y, i & 4 == 0 ? min.z : max.z)
        }
    }

    /// Whether `p` is in the box, its faces counted.
    public func contains(_ p: Point3) -> Bool {
        all((p.vector .>= min.vector) .& (p.vector .<= max.vector))
    }

    /// The least box holding both.
    public func union(_ other: Box3) -> Box3 {
        Box3(Point3(simd_min(min.vector, other.min.vector)), Point3(simd_max(max.vector, other.max.vector)))
    }

    /// The least box along the axes that holds this one after `transform`, which has no perspective.
    public func transformed(by transform: Transform3) -> Box3 {
        Box3(holding: corners.map(transform.moved))!
    }
}
