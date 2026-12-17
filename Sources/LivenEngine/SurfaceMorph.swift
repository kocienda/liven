import Foundation
import Metal
import simd

/// A surface and the shapes it moves between, baked once: its mesh at rest, and for each shape how far each vertex,
/// and what its normal is made from, moves for one unit of the shape's amount. A frame then sends only the amounts,
/// and the vertex function adds the shapes before it carries and places the vertex, so the surface and its shapes
/// stay on the GPU however it moves.
///
/// A vertex's normal is made one of two ways, as its rest mesh's is. A smooth vertex's is the cross of two tangents,
/// each a linear sum of the control points, so the blended tangents' cross is the exact normal at any amounts. A
/// vertex whose normal is a fan of crosses, at a crease or a corner, keeps its unnormalized fan sum and each shape's
/// derivative of it, a first-order blend that is close for moderate shapes and exact at rest.
package final class SurfaceMorph {
    /// The most amounts a surface blends at once.
    package static let most = 16
    /// The bytes of a vertex's rest frame as the shaders read it: two tangents, three floats each, then whether its
    /// normal is a fan sum.
    package static let restStride = 28
    /// The bytes of a vertex's change for one shape: its place, its first tangent and its second, three floats each.
    package static let deltaStride = 36
    /// The bytes of a vertex's pull: three floats.
    package static let pullStride = 12

    /// The surface at rest, with its shares of the carriers where it keeps them.
    package let base: SurfaceMesh
    /// How many shapes it blends.
    package let count: Int
    /// For each vertex of `base`: its two rest tangents, or for a fan vertex its rest fan sum and zero, each scaled so
    /// the larger is near unit length.
    package let restA: [SIMD3<Float>]
    package let restB: [SIMD3<Float>]
    package let fan: [Bool]
    /// For each shape, each vertex's change of place and of the two vectors its normal is made from, scaled as the
    /// rest vectors are.
    package let dPosition: [[SIMD3<Float>]]
    package let dA: [[SIMD3<Float>]]
    package let dB: [[SIMD3<Float>]]
    /// For each vertex, its pull toward the surfaces its cage is joined to (`CagePull`), worked at rest: the way the
    /// joined surfaces' normals point there, its length the share the blended normal takes of them. Nil for a cage
    /// joined to nothing, whose vertices read none.
    package let pull: [SIMD3<Float>]?
    /// For each shape, the most any vertex moves on each axis for one unit of its amount.
    private let reach: [SIMD3<Float>]

    private let lock = NSLock()
    private var uploaded: (device: ObjectIdentifier, rest: MTLBuffer, deltas: MTLBuffer, pull: MTLBuffer?)?

    package init(base: SurfaceMesh, restA: [SIMD3<Float>], restB: [SIMD3<Float>], fan: [Bool],
                 dPosition: [[SIMD3<Float>]], dA: [[SIMD3<Float>]], dB: [[SIMD3<Float>]], pull: [SIMD3<Float>]? = nil) {
        let n = base.positions.count
        precondition((1...Self.most).contains(dPosition.count), "a morph blends 1 to \(Self.most) shapes")
        precondition(restA.count == n && restB.count == n && fan.count == n, "a morph has one rest frame a vertex")
        precondition(dA.count == dPosition.count && dB.count == dPosition.count, "a morph has one change a shape")
        precondition((dPosition + dA + dB).allSatisfy { $0.count == n }, "a shape has one change a vertex")
        precondition(pull.map { $0.count == n } ?? true, "a morph has one pull a vertex")
        self.base = base
        count = dPosition.count
        self.restA = restA
        self.restB = restB
        self.fan = fan
        self.dPosition = dPosition
        self.dA = dA
        self.dB = dB
        self.pull = pull
        reach = dPosition.map { shape in shape.reduce(SIMD3<Float>.zero) { simd_max($0, simd_abs($1)) } }
    }

    /// The same morph with each vertex's open share on its rest mesh: the shares are cast once at rest and ride the
    /// vertex as it moves, so the shapes are kept and only the rest mesh is made again.
    package func opened(_ share: [Float]) -> SurfaceMorph {
        SurfaceMorph(base: base.opened(share), restA: restA, restB: restB, fan: fan, dPosition: dPosition, dA: dA, dB: dB, pull: pull)
    }

    /// The same morph with each vertex's normal pulled toward the surfaces its cage is joined to, as a rebuilt mesh
    /// of the cage is (`CagePull.applied(to:)`): the pull is worked at rest and applied to the normal the blend makes,
    /// before the carriers turn it. A pull with no vertex pulled gives the morph back.
    package func pulled(_ by: CagePull) -> SurfaceMorph {
        precondition(by.pulls.count == base.positions.count, "a cage's pull has one vector a vertex of its mesh at its level")
        guard !by.isEmpty else { return self }
        return SurfaceMorph(base: base, restA: restA, restB: restB, fan: fan, dPosition: dPosition, dA: dA, dB: dB,
                            pull: by.pulls.map { SIMD3<Float>($0) })
    }

    /// A unit normal `n` pulled by `pull`: blended toward the pull's way by its length, as `CagePull.applied(to:)`
    /// blends a rebuilt mesh's, and left as it is where there is no pull.
    static func pulled(_ n: SIMD3<Float>, by pull: SIMD3<Float>) -> SIMD3<Float> {
        let w = simd_length(pull)
        guard w > 0 else { return n }
        let blended = (1 - w) * n + pull
        let l = simd_length(blended)
        return l > 1e-12 ? blended / l : pull / w
    }

    /// Each vertex's place at `amounts`, one a shape, as the vertex function places it.
    package func positions(amounts: [Float]) -> [SIMD3<Float>] {
        base.positions.indices.map { v in
            var p = base.positions[v]
            for s in 0..<min(count, amounts.count) { p += amounts[s] * dPosition[s][v] }
            return p
        }
    }

    /// Each vertex's unit normal at `amounts`, as the vertex function makes it: a zero normal where the blend gives
    /// none, never a NaN.
    package func normals(amounts: [Float]) -> [SIMD3<Float>] {
        base.positions.indices.map { v in
            var a = restA[v], b = restB[v]
            for s in 0..<min(count, amounts.count) {
                a += amounts[s] * dA[s][v]
                b += amounts[s] * dB[s][v]
            }
            var n = fan[v] ? a : simd_cross(a, b)
            let l = simd_length(n)
            if l > 1e-12 { n /= l }
            return pull.map { Self.pulled(n, by: $0[v]) } ?? n
        }
    }

    /// A box that holds every vertex at `amounts`: the rest box grown on each axis by each shape's reach times its
    /// amount.
    package func bounds(amounts: [Float]) -> Box3 {
        var grow = SIMD3<Float>.zero
        for s in 0..<min(count, amounts.count) { grow += abs(amounts[s]) * reach[s] }
        let g = SIMD3<Double>(grow)
        return Box3(Point3(base.bounds.min.vector - g), Point3(base.bounds.max.vector + g))
    }

    /// The bytes it keeps, its rest mesh's apart.
    package var heldBytes: Int {
        let n = base.positions.count
        return n * (2 * MemoryLayout<SIMD3<Float>>.stride + 1) + 3 * count * n * MemoryLayout<SIMD3<Float>>.stride
            + (pull == nil ? 0 : n * MemoryLayout<SIMD3<Float>>.stride)
    }

    /// Its rest frames, `restStride` bytes a vertex, and its changes, `deltaStride` bytes a vertex and shape, shape
    /// by shape, and its pulls, `pullStride` bytes a vertex where it has them, as buffers on `device`: made the first
    /// time a device asks and kept.
    package func buffers(on device: MTLDevice) throws -> (rest: MTLBuffer, deltas: MTLBuffer, pull: MTLBuffer?) {
        lock.lock()
        defer { lock.unlock() }
        if let uploaded, uploaded.device == ObjectIdentifier(device) { return (uploaded.rest, uploaded.deltas, uploaded.pull) }
        let n = base.positions.count
        var rest = [UInt8](repeating: 0, count: n * Self.restStride)
        rest.withUnsafeMutableBytes { raw in
            for v in 0..<n {
                let at = v * Self.restStride
                Self.store(restA[v], raw, at)
                Self.store(restB[v], raw, at + 12)
                raw.storeBytes(of: UInt32(fan[v] ? 1 : 0), toByteOffset: at + 24, as: UInt32.self)
            }
        }
        var deltas = [UInt8](repeating: 0, count: count * n * Self.deltaStride)
        deltas.withUnsafeMutableBytes { raw in
            for s in 0..<count {
                for v in 0..<n {
                    let at = (s * n + v) * Self.deltaStride
                    Self.store(dPosition[s][v], raw, at)
                    Self.store(dA[s][v], raw, at + 12)
                    Self.store(dB[s][v], raw, at + 24)
                }
            }
        }
        guard n > 0,
              let restBuffer = rest.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }),
              let deltaBuffer = deltas.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
            throw LivenError("the GPU painter could not make a surface's shapes' buffers")
        }
        var pullBuffer: MTLBuffer?
        if let pull {
            var bytes = [UInt8](repeating: 0, count: n * Self.pullStride)
            bytes.withUnsafeMutableBytes { raw in
                for v in 0..<n { Self.store(pull[v], raw, v * Self.pullStride) }
            }
            pullBuffer = bytes.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }
            guard pullBuffer != nil else { throw LivenError("the GPU painter could not make a surface's pulls' buffer") }
        }
        uploaded = (ObjectIdentifier(device), restBuffer, deltaBuffer, pullBuffer)
        return (restBuffer, deltaBuffer, pullBuffer)
    }

    /// Three floats packed at `at`.
    private static func store(_ v: SIMD3<Float>, _ raw: UnsafeMutableRawBufferPointer, _ at: Int) {
        raw.storeBytes(of: v.x, toByteOffset: at, as: Float.self)
        raw.storeBytes(of: v.y, toByteOffset: at + 4, as: Float.self)
        raw.storeBytes(of: v.z, toByteOffset: at + 8, as: Float.self)
    }

    /// The counts the vertex function reads beside the amounts: how many shapes, the rest mesh's vertices, and 1
    /// where it has pulls to read.
    var counts: SIMD4<UInt32> { SIMD4(UInt32(count), UInt32(base.positions.count), pull == nil ? 0 : 1, 0) }
}

/// A vertex's rest frame as the shaders' `MorphRest` lays it out: `SurfaceMorph.restStride` bytes.
package struct PaintMorphRest {
    package var a: (Float, Float, Float)
    package var b: (Float, Float, Float)
    package var fan: UInt32
}

/// A vertex's change for one shape as the shaders' `MorphDelta` lays it out: `SurfaceMorph.deltaStride` bytes.
package struct PaintMorphDelta {
    package var dp: (Float, Float, Float)
    package var da: (Float, Float, Float)
    package var db: (Float, Float, Float)
}
