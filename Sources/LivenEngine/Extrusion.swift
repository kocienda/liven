import CoreGraphics
import Foundation
import simd

/// A flat path given thickness: a slab whose two faces are the path's fill and whose walls stand on every edge of
/// that fill, a hole's walls facing into the hole. The path is written flat with y down about its own origin; the
/// slab is built with y up, its front face at `thick / 2` toward the viewer and its back at `-thick / 2`, so a
/// caller stands it in its space by one transform. It is cut once, at a tolerance fixed by the path's own size, and
/// carries no address, since a slab has no `(along, around)`; it is laid instead by its path's own x and y on its
/// faces and by the length round each outline and the depth from its front face on its walls (`SurfaceMesh.lay`).
public struct ExtrusionSpec: Hashable, Sendable {
    /// One element of the path, as Core Graphics walks it.
    public enum Element: Hashable, Sendable {
        case move(SIMD2<Double>)
        case line(SIMD2<Double>)
        case quad(SIMD2<Double>, SIMD2<Double>)
        case cubic(SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)
        case close
    }

    /// The path, y down.
    public var elements: [Element]
    /// What is solid: the even-odd rule, or else the nonzero winding rule.
    public var evenOdd: Bool
    /// The whole thickness, half each way from the path's plane.
    public var thick: Double

    public init(path: CGPath, evenOdd: Bool = false, thick: Double) {
        self.elements = Self.elements(of: path)
        self.evenOdd = evenOdd
        self.thick = thick
    }

    /// A path's elements, as Core Graphics walks it.
    package static func elements(of path: CGPath) -> [Element] {
        var elements: [Element] = []
        path.applyWithBlock { e in
            let p = e.pointee.points
            func v(_ k: Int) -> SIMD2<Double> { SIMD2(Double(p[k].x), Double(p[k].y)) }
            switch e.pointee.type {
            case .moveToPoint: elements.append(.move(v(0)))
            case .addLineToPoint: elements.append(.line(v(0)))
            case .addQuadCurveToPoint: elements.append(.quad(v(0), v(1)))
            case .addCurveToPoint: elements.append(.cubic(v(0), v(1), v(2)))
            case .closeSubpath: elements.append(.close)
            @unknown default: break
            }
        }
        return elements
    }

    /// The path the elements make.
    public var path: CGPath { Self.path(of: elements) }

    /// The path a list of elements makes.
    package static func path(of elements: [Element]) -> CGPath {
        let path = CGMutablePath()
        func p(_ v: SIMD2<Double>) -> CGPoint { CGPoint(x: v.x, y: v.y) }
        for element in elements {
            switch element {
            case .move(let a): path.move(to: p(a))
            case .line(let a): path.addLine(to: p(a))
            case .quad(let c, let a): path.addQuadCurve(to: p(a), control: p(c))
            case .cubic(let c1, let c2, let a): path.addCurve(to: p(a), control1: p(c1), control2: p(c2))
            case .close: path.closeSubpath()
            }
        }
        return path
    }

    /// How far a flattened curve may stand from the curve: a four-thousandth of the path's larger side, and no
    /// finer than a hundredth of a px, so a slab is cut the same whatever picture it is seen in.
    package var tolerance: Double {
        let box = path.boundingBoxOfPath
        let side = box.isNull ? 0 : Double(max(box.width, box.height))
        return max(0.01, side / 4000)
    }

    /// Two wall segments whose normals part by less than this many degrees share one normal where they meet, so a
    /// curve shades as a curve; a sharper join keeps a normal each, and the corner stays a corner.
    package static let creaseAngle = 30.0

    /// The slab's surface: each face's triangles with that face's normal, then each outline's wall, two triangles a
    /// segment, every vertex's address zero, and each laid by the path's own x and y, y down, on a face, and on a
    /// wall by its length round its outline from the outline's first point and its depth from the front face.
    package func mesh() throws -> SurfaceMesh {
        guard thick > 0, thick.isFinite else { throw LivenError("a slab's thickness must be more than 0, not \(thick)") }
        let (triangles, outlines) = Tessellator.solid(path, rule: evenOdd ? .evenOdd : .winding, tolerance: tolerance)
        guard !triangles.isEmpty else { throw LivenError("a slab's path fills nothing") }
        let h = Float(thick / 2)
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        var lay: [SIMD2<Float>] = []
        for (z, n) in [(h, SIMD3<Float>(0, 0, 1)), (-h, SIMD3<Float>(0, 0, -1))] {
            for t in triangles {
                indices.append(UInt32(positions.count))
                positions.append(SIMD3(t.x, -t.y, z))
                normals.append(n)
                lay.append(t)
            }
        }
        // The outlines with y up, each turned so its wall's normals point out of what is solid.
        let lines = outlines.map { $0.map { SIMD2<Double>(Double($0.x), -Double($0.y)) } }
        let crease = cos(Self.creaseAngle * .pi / 180)
        for line in lines {
            let n = line.count
            guard n >= 2 else { continue }
            let side = Self.outwardSign(of: line, among: lines)
            var out: [SIMD2<Double>] = []
            for i in 0 ..< n {
                let d = line[(i + 1) % n] - line[i]
                let length = simd_length(d)
                out.append(length > 0 ? side * SIMD2(-d.y, d.x) / length : .zero)
            }
            /// The normal at the joint before segment `i`, from segment `i`'s side of it.
            func joint(_ i: Int, of segment: Int) -> SIMD2<Double> {
                let a = out[(i + n - 1) % n], b = out[i % n]
                guard simd_dot(a, b) > crease else { return out[segment] }
                let sum = a + b
                return simd_length(sum) > 0 ? simd_normalize(sum) : out[segment]
            }
            // How far round the outline each of its points stands from its first.
            var round = [Float](repeating: 0, count: n + 1)
            for i in 0 ..< n { round[i + 1] = round[i] + Float(simd_distance(line[(i + 1) % n], line[i])) }
            for i in 0 ..< n where out[i] != .zero {
                let p = line[i], q = line[(i + 1) % n]
                let np = joint(i, of: i), nq = joint(i + 1, of: i)
                let base = UInt32(positions.count)
                for (v, m, length) in [(p, np, round[i]), (q, nq, round[i + 1])] {
                    positions.append(SIMD3(Float(v.x), Float(v.y), h))
                    normals.append(SIMD3(Float(m.x), Float(m.y), 0))
                    positions.append(SIMD3(Float(v.x), Float(v.y), -h))
                    normals.append(SIMD3(Float(m.x), Float(m.y), 0))
                    lay += [SIMD2(length, 0), SIMD2(length, 2 * h)]
                }
                indices += [base, base + 2, base + 3, base, base + 3, base + 1]
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, lay: lay)
    }

    /// Flat art laid on a slab's face: triangles written as the slab's path is, flat with y down, set at depth `z`,
    /// a face's own depth and a quarter px past it, each vertex with the face's normal, toward the viewer for a
    /// positive `z` and away for a negative one.
    package static func faceArt(triangles: [SIMD2<Float>], z: Double) -> SurfaceMesh {
        let n = SIMD3<Float>(0, 0, z < 0 ? -1 : 1)
        let positions = triangles.map { SIMD3<Float>($0.x, -$0.y, Float(z)) }
        return SurfaceMesh(positions: positions, normals: Array(repeating: n, count: positions.count), indices: (0 ..< UInt32(positions.count)).map { $0 })
    }

    /// How far art stands off the face it lies on, as art over a loft stands off its surface.
    package static let artLift = 0.25

    /// 1 where a line's left side, turning counter-clockwise from its way, is outside what the lines bound by the
    /// even-odd rule, and -1 where it is inside: read at a point just off the middle of its longest segment.
    static func outwardSign(of line: [SIMD2<Double>], among lines: [[SIMD2<Double>]]) -> Double {
        let n = line.count
        var best = 0, longest = -1.0
        for i in 0 ..< n {
            let length = simd_length(line[(i + 1) % n] - line[i])
            if length > longest { longest = length; best = i }
        }
        let a = line[best], b = line[(best + 1) % n]
        let d = (b - a) / max(longest, 1e-12)
        let probe = (a + b) / 2 + SIMD2(-d.y, d.x) * max(longest * 1e-4, 1e-6)
        return inside(probe, lines) ? -1 : 1
    }

    /// Whether a point is inside an odd number of the closed lines.
    static func inside(_ p: SIMD2<Double>, _ lines: [[SIMD2<Double>]]) -> Bool {
        var odd = false
        for line in lines {
            let n = line.count
            var j = n - 1
            for i in 0 ..< n {
                let a = line[i], b = line[j]
                if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { odd.toggle() }
                j = i
            }
        }
        return odd
    }
}
