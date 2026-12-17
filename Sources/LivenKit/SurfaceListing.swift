import Foundation
import LivenEngine

/// A reading of what a picture's surfaces are made of, which `liven timing --surfaces` prints: nothing a movie
/// writes and nothing a picture is drawn by.
public struct SurfaceListing {
    /// One surface as it is drawn at a moment.
    public struct Row {
        /// Its shape's `id`, scoped as the movie knows it, or `shape <n>` for one with none.
        public var name: String
        /// `relief loft`, `plain loft`, `rings in space`, `cage`, `cage morph`, `slab`, `shell` or `art`.
        public var kind: String
        /// The step of the size it is drawn at.
        public var step: Int
        public var vertices: Int
        public var triangles: Int
        /// For a loft, its grid: columns round by rows along.
        public var grid: (around: Int, along: Int)?
    }
    public var rows: [Row] = []

    /// The kinds in the order their totals are printed.
    public static let kinds = ["relief loft", "plain loft", "rings in space", "cage", "cage morph", "slab", "shell", "art"]

    /// The rows largest first, then a total a kind, as lines of text. `limit` keeps the first rows alone.
    public func text(limit: Int? = nil) -> String {
        let sorted = rows.sorted { ($0.triangles, $1.name) > ($1.triangles, $0.name) }
        var lines = ["triangles  vertices  step  grid        kind         surface"]
        for r in sorted.prefix(limit ?? sorted.count) {
            let grid = r.grid.map { "\($0.around)x\($0.along)" } ?? "-"
            lines.append(String(format: "%9d %9d %5d  %-10@  %-11@  %@", r.triangles, r.vertices, r.step, grid as NSString, r.kind as NSString, r.name as NSString))
        }
        if let limit, sorted.count > limit { lines.append("… and \(sorted.count - limit) smaller") }
        let all = max(1, rows.reduce(0) { $0 + $1.triangles })
        for kind in SurfaceListing.kinds {
            let of = rows.filter { $0.kind == kind }
            guard !of.isEmpty else { continue }
            let n = of.reduce(0) { $0 + $1.triangles }
            lines.append(String(format: "%9d %9d  %@: %d surfaces, %.1f%%", n, of.reduce(0) { $0 + $1.vertices }, kind as NSString, of.count, 100 * Double(n) / Double(all)))
        }
        lines.append(String(format: "%9d %9d  in all: %d surfaces", rows.reduce(0) { $0 + $1.triangles }, rows.reduce(0) { $0 + $1.vertices }, rows.count))
        return lines.joined(separator: "\n")
    }

    /// The rows' triangles summed by `key` of each name, largest first: a sheet's by part, say.
    public func totals(by key: (String) -> String) -> [(name: String, surfaces: Int, triangles: Int)] {
        var out: [String: (Int, Int)] = [:]
        for r in rows {
            let k = key(r.name)
            out[k] = ((out[k]?.0 ?? 0) + 1, (out[k]?.1 ?? 0) + r.triangles)
        }
        return out.map { ($0.key, $0.value.0, $0.value.1) }.sorted { ($0.2, $1.0) > ($1.2, $0.0) }
    }
}

extension Scene {
    /// Every surface the picture at `t` draws, each as it is sampled for the size it is drawn at.
    public func surfaceListing(at t: Double) -> SurfaceListing {
        let idOf = Dictionary(named.compactMap { name, target -> (Int, String)? in
            if case .shape(let n) = target { return (n, name) }
            return nil
        }, uniquingKeysWith: { a, b in min(a, b) })
        let lens = formLens(at: t), shot = liveShot(at: t)
        var listing = SurfaceListing()
        for (n, a) in actors.enumerated() where formPlaces[n] != nil {
            if !drawsForm(n, inShot: shot) { continue }
            if let i = a.parent, groupPose(i, t) == nil { continue }
            guard let (p, _) = framePose(a, t), let drawn = formDrawn(n, p, at: t, lens: lens), let surface = drawn.surface else { continue }
            let name = idOf[n] ?? "shape \(n)"
            var kind = "art"
            var grid: (around: Int, along: Int)?
            if !surface.art, let mesh = a.shape as? MeshShape {
                if mesh.shell != nil {
                    kind = "shell"
                } else if mesh.thick != nil {
                    kind = "slab"
                } else {
                    let loft = sized(n, step: surface.step)?.loft
                    kind = mesh.cage != nil ? (surface.morph != nil ? "cage morph" : "cage") : mesh.free != nil ? "rings in space" : loft?.spec.reliefs.isEmpty == false ? "relief loft" : "plain loft"
                    if let loft { grid = loft.gridSize }
                }
            }
            listing.rows.append(.init(name: name, kind: kind, step: surface.step, vertices: surface.mesh.positions.count,
                                      triangles: surface.mesh.indices.count / 3, grid: grid))
            if let stroke = surface.stroke {
                listing.rows.append(.init(name: name + " (stroke)", kind: "art", step: surface.step, vertices: stroke.positions.count,
                                          triangles: stroke.indices.count / 3, grid: nil))
            }
        }
        return listing
    }
}
