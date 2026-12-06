import Foundation
import simd

/// How a camera lays the world on the picture.
public enum Lens: Equatable, Sendable {
    /// No narrowing with distance: `height` units of the world fill the picture top to bottom, however far away.
    case orthographic(height: Double)
    /// Things narrow as they recede: the picture spans `fieldOfView` radians top to bottom, seen from the eye.
    case perspective(fieldOfView: Double)

    /// The width of 35 mm film's frame, its longer side, in millimeters.
    public static let filmWidth = 36.0

    /// A perspective lens of focal length `millimeters` on 35 mm film laid across the picture's longer side, for a
    /// picture `aspect` times as wide as it is tall: 36 mm of film spans the picture's width when it is wide or
    /// square and its height when it is tall, and the field top to bottom follows from that.
    public static func perspective(focalLength millimeters: Double, aspect: Double) -> Lens {
        let tall = filmWidth / 2 / millimeters
        let half = aspect >= 1 ? tall / aspect : tall
        return .perspective(fieldOfView: 2 * atan(half))
    }
}

/// A camera: an eye, what it looks at, which way is up for it, a lens, and the nearest and farthest distances it
/// draws. It gives two matrices. `view` takes the world into the camera's own space, where the eye is the origin,
/// x is right, y is up and the camera looks down the negative z axis, so the space stays right-handed.
/// `projection` takes that space to clip coordinates as Metal has them: x from -1 at the left to 1 at the right,
/// y from -1 at the bottom to 1 at the top, and z from 0 at `near` to 1 at `far`, after the division by w.
public struct Camera: Equatable, Sendable {
    public var eye: Point3
    public var target: Point3
    public var up: Direction3
    public var lens: Lens
    public var near: Double
    public var far: Double
    /// A turn of the camera about its line of sight, in radians, positive counter-clockwise seen from the tip of
    /// its forward direction: the camera's up tips toward its right, so the world on the picture turns
    /// counter-clockwise.
    public var roll: Double

    public init(eye: Point3, target: Point3, up: Direction3 = .up, lens: Lens, near: Double, far: Double,
                roll: Double = 0) {
        self.eye = eye
        self.target = target
        self.up = up
        self.lens = lens
        self.near = near
        self.far = far
        self.roll = roll
    }

    /// The camera a flat movie is seen by: straight down the z axis at the middle of a frame `width` by `height`,
    /// one unit of the world a pixel, the frame's plane at z 0 and `depth` drawn on either side of it.
    public static func flat(width: Double, height: Double, depth: Double = 1) -> Camera {
        Camera(eye: Point3(width / 2, height / 2, depth), target: Point3(width / 2, height / 2, 0),
               lens: .orthographic(height: height), near: 0, far: 2 * depth)
    }

    /// The camera's right, up and forward in the world, each of length 1. A camera whose eye is its target looks
    /// away from the viewer, and one looking straight along its `up` takes the next axis round as its up.
    /// The `roll` turns right and up about forward.
    public var axes: (right: Direction3, up: Direction3, forward: Direction3) {
        let forward = (target - eye).unit ?? -Direction3.near
        var right = forward.cross(up).unit
        if right == nil {
            // Looking along `up`: nothing says which way the picture's top is. Take an axis the look is square to.
            let spare = abs(forward.y) < 0.9 ? Direction3.up : -Direction3.near
            right = forward.cross(spare).unit
        }
        let r = right ?? .right
        let u = r.cross(forward)
        if roll == 0 { return (r, u, forward) }
        let c = cos(roll), s = sin(roll)
        return (r * c - u * s, u * c + r * s, forward)
    }

    /// The world into the camera's space.
    public var view: Transform3 {
        let (r, u, f) = axes
        let e = eye.vector
        return Transform3(simd_double4x4(rows: [
            SIMD4(r.vector, -simd_dot(r.vector, e)),
            SIMD4(u.vector, -simd_dot(u.vector, e)),
            SIMD4(-f.vector, simd_dot(f.vector, e)),
            SIMD4(0, 0, 0, 1),
        ]))
    }

    /// The camera's space into clip coordinates, for a picture `aspect` times as wide as it is tall.
    public func projection(aspect: Double) -> Transform3 {
        let depth = far - near
        switch lens {
        case .orthographic(let height):
            let width = height * aspect
            return Transform3(simd_double4x4(rows: [
                SIMD4(2 / width, 0, 0, 0),
                SIMD4(0, 2 / height, 0, 0),
                SIMD4(0, 0, -1 / depth, -near / depth),
                SIMD4(0, 0, 0, 1),
            ]))
        case .perspective(let fieldOfView):
            let k = 1 / tan(fieldOfView / 2)
            return Transform3(simd_double4x4(rows: [
                SIMD4(k / aspect, 0, 0, 0),
                SIMD4(0, k, 0, 0),
                SIMD4(0, 0, -far / depth, -near * far / depth),
                SIMD4(0, 0, -1, 0),
            ]))
        }
    }

    /// The world into clip coordinates: the view, then the projection.
    public func clip(aspect: Double) -> Transform3 { projection(aspect: aspect) * view }

    /// The ray into the world through a place on the picture, given as clip x and y (-1 to 1 each, y up), starting
    /// on the near plane. Under an orthographic lens every such ray runs the way the camera looks; under a
    /// perspective lens each runs out from the eye.
    public func ray(throughClipX x: Double, y: Double, aspect: Double) -> Ray? {
        let (r, u, f) = axes
        switch lens {
        case .orthographic(let height):
            let origin = eye + r * (x * height * aspect / 2) + u * (y * height / 2) + f * near
            return Ray(from: origin, along: f)
        case .perspective(let fieldOfView):
            let t = tan(fieldOfView / 2)
            // The point of the plane one unit ahead that the place on the picture shows.
            let ahead = f + r * (x * t * aspect) + u * (y * t)
            return Ray(from: eye + ahead * near, along: ahead)
        }
    }
}
