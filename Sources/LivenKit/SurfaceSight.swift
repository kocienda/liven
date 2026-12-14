import Foundation
import simd
import LivenEngine

/// What can be seen of a member from some ways, for `liven measure`'s `from`: a place is seen where a ray from it
/// toward one of the ways leaves every surface drawn, art aside, behind. A place facing away is seen all the same if
/// nothing stands in front of it, since a surface's back is part of the picture. With no ways, everything is seen.
///
/// A surface's whole is measured without it, which counts a fold or a lump that lies inside the head or under its own
/// skin, where no view shows it; with it, a measure counts only what some view of the picture could show.
public struct SurfaceSight {
    /// How far, member px, a ray starts out from the place it is cast from, so that the place's own triangles do not
    /// hide it.
    public static let start = 0.25

    let rays: MeshRays?
    /// The unit ways toward the viewer, in the world.
    let ways: [SIMD3<Double>]
    /// `start` in the world's px.
    let offset: Double

    /// The sight of `reading` from `from`, ways toward the viewer in `measured`'s member space, x right, y up and z
    /// toward the viewer.
    public init(_ reading: SurfaceReading, measured: SurfaceReading.Surface, from: [SIMD3<Double>]) {
        let toWorld = measured.toMember?.inverse
        ways = from.compactMap { d -> SIMD3<Double>? in
            let w = toWorld.map { $0.applied(to: Direction3(d)).vector } ?? d
            let l = simd_length(w)
            return l > 0 ? w / l : nil
        }
        offset = SurfaceSight.start * (measured.scale > 0 ? measured.scale : 1)
        guard !ways.isEmpty else { rays = nil; return }
        var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
        for s in reading.surfaces where s.kind != "art" { triangles += SurfaceMeasures.triangles(of: s) }
        rays = MeshRays(triangles: triangles)
    }

    /// Whether anything is left out: false where no way was given.
    public var looks: Bool { rays != nil }

    /// Whether `p`, a point in the world, is seen from any of the ways.
    public func sees(_ p: SIMD3<Double>) -> Bool {
        guard let rays else { return true }
        for d in ways {
            guard let ray = Ray(from: Point3(p + d * offset), along: Direction3(d)) else { continue }
            if rays.farthestHit(ray) == nil { return true }
        }
        return false
    }

    /// For each vertex of `surface`, whether it is seen.
    public func seen(_ surface: SurfaceReading.Surface) -> [Bool] {
        guard looks else { return Array(repeating: true, count: surface.points.count) }
        return surface.points.map(sees)
    }
}
