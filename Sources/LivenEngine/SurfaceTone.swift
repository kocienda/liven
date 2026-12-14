import Foundation

/// The step from a surface's normal and the light to the tone it is painted in, worked on the CPU exactly as the
/// fragment shader works it (`surface_color` in `Shaders.swift`), so a measure of a surface's tones reads the tone the
/// picture paints. `SurfaceToneTests` paints surfaces and holds each pixel to it.
///
/// A tone is a place on the ramp: 0 the surface's color, 1 its shade, then each deeper tone. Stepped, the place is a
/// whole number; smooth, it may fall between two tones, the share of the next one blended in.
public struct SurfaceTone: Equatable {
    /// The dot with the light past which the surface is its color.
    public var threshold: Double
    /// The tones the light steps the surface through, 1 for a surface painted in its color alone.
    public var tones: Int
    /// 0 where no hollow is toned; else every tone the ramp holds, `tones` of them stepped through by the light and
    /// the rest stepped on into by how far a vertex is sunk under its surface.
    public var hollow: Int
    /// The tones blended across the facing rather than stepped.
    public var smooth: Bool
    /// The dot with the light past which the cap of shine is painted; past 1, none.
    public var shineEdge: Double

    public init(threshold: Double, tones: Int, hollow: Int = 0, smooth: Bool = false, shineEdge: Double = 2) {
        self.threshold = threshold
        self.tones = tones
        self.hollow = hollow
        self.smooth = smooth
        self.shineEdge = shineEdge
    }

    /// As the painter fills a surface's row from its paint (`PaintPicture`): a paint with no shade one tone, and the
    /// last of the deeper tones its hollows' where the mesh keeps how far each vertex is sunk.
    package init(paint: SurfacePaint, mesh: SurfaceMesh) {
        let ramp = paint.shade == nil ? 1 : min(2 + paint.deeper.count, SurfacePaint.mostTones)
        let spare = paint.shade == nil || mesh.sunk == nil ? 0 : min(max(paint.hollow, 0), ramp - 2)
        self.init(threshold: paint.threshold, tones: ramp - spare, hollow: spare > 0 ? ramp : 0, smooth: paint.smooth,
                  shineEdge: paint.shade != nil ? paint.shine.flatMap { $0.width > 0 ? $0.edge : nil } ?? 2 : 2)
    }

    /// Whether the surface is toned by the light at all.
    public var toned: Bool { tones > 1 }

    /// The place on the ramp a surface whose unit normal has `dot` with the unit way toward the light is painted, sunk
    /// `sunk` hollows under its surface; nil where the cap of shine is painted. As `surface_color` works it, in the
    /// shader's own order.
    public func place(dot d: Double, sunk: Double = 0) -> Double? {
        guard toned else { return 0 }
        let sunk = hollow != 0 ? max(sunk, 0) : 0
        if d > shineEdge, sunk < 1 { return nil }
        let last = max(tones, 2) - 1
        let most = hollow != 0 ? max(hollow - 1, last) : last
        let span = (threshold + 1) / Double(last)
        if smooth {
            let q = span > 0 ? min(max((threshold - d) / span + 0.5, 0), Double(last)) : (d > threshold ? 0 : Double(last))
            return min(q + sunk, Double(most))
        }
        let i: Int
        if d > threshold {
            i = 0
        } else if last == 1 {
            i = 1
        } else {
            i = span > 0 ? min(1 + Int(((threshold - d) / span).rounded(.down)), last) : last
        }
        return Double(min(i + Int(sunk.rounded(.down)), most))
    }

    /// The tone a place falls in: the nearer of the two it blends between.
    public func tone(dot d: Double, sunk: Double = 0) -> Int? {
        place(dot: d, sunk: sunk).map { Int($0.rounded()) }
    }
}
