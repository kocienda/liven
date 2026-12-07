import CoreGraphics
import Foundation
import Metal
import simd

/// A surface in depth: triangles over vertices in the surface's own space, each vertex with the surface's normal
/// there. It never changes once made, so its vertices go to the GPU once a device and every picture after reads the
/// same buffers: a surface that turns is the same mesh under another place.
public final class SurfaceMesh {
    package let positions: [SIMD3<Float>]
    package let normals: [SIMD3<Float>]
    /// Three to a triangle, into `positions`.
    package let indices: [UInt32]
    /// What the vertices reach in the surface's own space.
    package let bounds: Box3
    /// Unique in the process.
    package let id: UInt64

    /// The ids handed out so far.
    private final class Counter {
        let lock = NSLock()
        var next: UInt64 = 0
    }
    private static let counter = Counter()

    private let lock = NSLock()
    private var uploaded: (device: ObjectIdentifier, vertices: MTLBuffer, indices: MTLBuffer)?

    package init(positions: [SIMD3<Float>], normals: [SIMD3<Float>], indices: [UInt32]) {
        precondition(positions.count == normals.count, "a surface has one normal a vertex")
        self.positions = positions
        self.normals = normals
        self.indices = indices
        bounds = Box3(holding: positions.map { Point3(Double($0.x), Double($0.y), Double($0.z)) }) ?? Box3(.origin, .origin)
        Self.counter.lock.lock()
        Self.counter.next += 1
        id = Self.counter.next
        Self.counter.lock.unlock()
    }

    /// The bytes of a vertex as the shaders read it: its place, then its normal, each three floats.
    package static let vertexStride = 24

    /// The surface's vertices, interleaved, and its indices, as buffers on `device`: made the first time a device
    /// asks and kept.
    package func buffers(on device: MTLDevice) throws -> (vertices: MTLBuffer, indices: MTLBuffer) {
        lock.lock()
        defer { lock.unlock() }
        if let uploaded, uploaded.device == ObjectIdentifier(device) { return (uploaded.vertices, uploaded.indices) }
        var interleaved: [Float] = []
        interleaved.reserveCapacity(positions.count * 6)
        for (p, n) in zip(positions, normals) { interleaved += [p.x, p.y, p.z, n.x, n.y, n.z] }
        guard !interleaved.isEmpty, !indices.isEmpty,
              let vertices = interleaved.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }),
              let indexBuffer = indices.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
            throw LivenError("the GPU painter could not make a surface's buffers")
        }
        uploaded = (ObjectIdentifier(device), vertices, indexBuffer)
        return (vertices, indexBuffer)
    }
}

/// How a surface is painted in one picture: its color and, toned, its shade, the light it is stepped by, how its
/// normals reach the world, and the band of surfaces that settle among themselves by depth in a flat picture.
public struct SurfacePaint {
    package var color: CGColor
    /// The tone painted where the surface faces from the light; nil for one tone.
    package var shade: CGColor?
    /// The surface is its color where its normal's dot with the light is past this, and its shade elsewhere.
    package var threshold: Double
    /// Flat art laid on another surface: painted in its color alone, over that surface, writing no depth.
    package var art: Bool
    /// The surface's own space to the world, by whose inverse transpose its normals reach the world.
    package var toWorld: Transform3
    /// The unit way toward the light in the world.
    package var light: Direction3
    /// In a flat picture, surfaces of one band settle what hides what among themselves by depth, and bands are
    /// painted in the order their first surface is. A picture seen through a camera reads none of it.
    package var band: Int

    package init(color: CGColor, shade: CGColor? = nil, threshold: Double = 0, art: Bool = false, toWorld: Transform3 = .identity,
                 light: Direction3 = Direction3(0, 0, 1), band: Int = 0) {
        self.color = color
        self.shade = shade
        self.threshold = threshold
        self.art = art
        self.toWorld = toWorld
        self.light = light
        self.band = band
    }
}

/// The surfaces a process makes, shared by everything that asks for an equal one, and how many it has made: a
/// picture reads the count before and after it is painted, so a turning surface is seen to make none.
package final class SurfaceCache {
    package static let shared = SurfaceCache()

    private struct Entry {
        var loft: Loft
        var mesh: SurfaceMesh
        var used: UInt64

        var size: Int { mesh.positions.count * 2 * MemoryLayout<SIMD3<Float>>.stride + mesh.indices.count * MemoryLayout<UInt32>.stride }
    }

    private let lock = NSLock()
    private var count = 0
    private let cap: Int
    private var entries: [LoftSpec: Entry] = [:]
    /// Art lifted onto a surface, by the surface's spec, the address, the art's triangles and the edge it is cut to.
    private struct ArtKey: Hashable {
        var spec: LoftSpec
        var address: SurfaceAddress
        var triangles: [SIMD2<Float>]
        var maxEdge: Double
    }
    private var arts: [ArtKey: (mesh: SurfaceMesh, used: UInt64)] = [:]
    private var artHeld = 0
    private var held = 0
    private var tick: UInt64 = 0

    /// A cache that holds at most `cap` bytes of meshes: a quarter of a gigabyte for the process's own.
    package init(cap: Int = 1 << 28) {
        self.cap = max(0, cap)
    }

    /// How many surfaces this cache has made since it was.
    package var made: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }

    /// Art lifted onto `loft` at `address` (`SurfaceArt.lift`), made the first time it is asked for and shared after,
    /// so art that rests on a surface that turns is lifted once.
    package func art(triangles: [SIMD2<Float>], on loft: Loft, at address: SurfaceAddress, maxEdge: Double) -> SurfaceMesh {
        let key = ArtKey(spec: loft.spec, address: address, triangles: triangles, maxEdge: maxEdge)
        lock.lock()
        tick += 1
        if arts[key] != nil {
            arts[key]!.used = tick
            let mesh = arts[key]!.mesh
            lock.unlock()
            return mesh
        }
        lock.unlock()
        let mesh = SurfaceArt.lift(triangles: triangles, loft: loft, at: address, maxEdge: maxEdge)
        let size = mesh.positions.count * 2 * MemoryLayout<SIMD3<Float>>.stride + mesh.indices.count * MemoryLayout<UInt32>.stride
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = arts[key] { return kept.mesh }
        guard size <= cap else { return mesh }
        arts[key] = (mesh, tick)
        artHeld += size
        if artHeld > cap {
            let floor = cap - cap / 8
            for (old, kept) in arts.sorted(by: { $0.value.used < $1.value.used }) where old != key {
                guard artHeld > floor else { break }
                artHeld -= kept.mesh.positions.count * 2 * MemoryLayout<SIMD3<Float>>.stride + kept.mesh.indices.count * MemoryLayout<UInt32>.stride
                arts[old] = nil
            }
        }
        return mesh
    }

    /// The loft of a spec and its mesh, lofted the first time the spec is asked for and shared after: every use whose
    /// rings fill to the same numbers draws one mesh.
    package func mesh(for spec: LoftSpec) throws -> (Loft, SurfaceMesh) {
        lock.lock()
        tick += 1
        if entries[spec] != nil {
            entries[spec]!.used = tick
            let entry = entries[spec]!
            lock.unlock()
            return (entry.loft, entry.mesh)
        }
        lock.unlock()
        let loft = try Loft(spec)
        let mesh = loft.mesh()
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = entries[spec] { return (kept.loft, kept.mesh) }
        let entry = Entry(loft: loft, mesh: mesh, used: tick)
        guard entry.size <= cap else { return (loft, mesh) }
        tick += 1
        entries[spec] = Entry(loft: loft, mesh: mesh, used: tick)
        held += entry.size
        if held > cap {
            // The least recently used go until the cache is an eighth under its cap.
            let floor = cap - cap / 8
            for (old, kept) in entries.sorted(by: { $0.value.used < $1.value.used }) where old != spec {
                guard held > floor else { break }
                held -= kept.size
                entries[old] = nil
            }
        }
        return (loft, mesh)
    }
}
