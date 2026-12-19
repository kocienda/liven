import Foundation
import CoreGraphics
import LivenEngine
import simd

extension MeshShape {
    /// A mesh's `edge_line = { width, color, where, outline }`: the line the painter finds in the picture where this
    /// surface ends in front of another or crosses one (`SurfacePaint.EdgeLine`). Its width is in px of the member,
    /// scaled with its use as `rim` and `hollow` are when it is drawn; its color a role or hex, nil for the mesh's own
    /// deepest tone; `where` is `same-tone` (only where the picture is one tone either side) or `always`; `outline`
    /// draws it against anything, the ground included, rather than only against another surface of its use.
    struct EdgeLineKeys: Equatable {
        let width: Double
        let color: CGColor?
        let always: Bool
        let outline: Bool

        /// The line as the painter takes it, its width carried into the world by the surface's place there.
        func painted(toWorld: Transform3) -> SurfacePaint.EdgeLine {
            let m = toWorld.matrix
            let scale = (simd_length(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z)) + simd_length(SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z))
                + simd_length(SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z))) / 3
            return SurfacePaint.EdgeLine(width: width * scale, color: color, always: always, outline: outline)
        }
    }

    /// The keys `edge_line` takes.
    static let edgeLineKeys = ["width", "color", "where", "outline"]

    /// A mesh's `edge_line`, nil where it writes none or writes `width = 0`, so a member's param can leave its line out
    /// as it can leave out any other key. A shell and a lock may ask for one of their own; a relief and a
    /// region, part of their host's surface, refuse it as no key of theirs.
    static func readEdgeLine(_ t: Table, _ env: Env) throws -> EdgeLineKeys? {
        guard t.has("edge_line") else { return nil }
        guard let line = try? t.table("edge_line") else {
            throw LivenError("\(t.here("edge_line")) is a table, `{ width, color, where, outline }`: the line drawn where this mesh ends in front of another surface or crosses one")
        }
        for key in line.values.keys.sorted() where !edgeLineKeys.contains(key) {
            throw LivenError("\(line.here(key)): `edge_line` takes \(edgeLineKeys.map { "`\($0)`" }.joined(separator: ", ")), not `\(key)`")
        }
        guard let width = try line.number("width") else {
            throw LivenError("`\(line.path)` needs `width`, how wide the line is in px of the member, 0 for no line")
        }
        guard width >= 0, width.isFinite else { throw LivenError("\(line.here("width")) is how wide the line is in px of the member, 0 for no line") }
        if width == 0 { return nil }
        var color: CGColor?
        if let word = try line.string("color") {
            guard case .color(let c) = try Fill.named(word, env.style, at: "`\(line.path).color`") else {
                throw LivenError("\(line.here("color")) is the line's color, a role or hex, and takes no gradient")
            }
            color = c
        }
        let always: Bool
        switch try line.string("where") ?? "same-tone" {
        case "same-tone": always = false
        case "always": always = true
        case let other: throw LivenError("\(line.here("where")) is `same-tone`, only where the picture is one tone either side, or `always`, not `\(other)`")
        }
        return EdgeLineKeys(width: width, color: color, always: always, outline: try line.bool("outline"))
    }
}
