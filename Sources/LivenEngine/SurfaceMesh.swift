import CoreGraphics
import Foundation
import Metal
import simd

/// A vertex's shares of the carriers its surface carries regions by: at most four, each in 0 to 1 and summing to at
/// most 1, by the carriers' indices; a slot it does not use has share 0.
public struct CarriedShare: Equatable, Sendable {
    public var share: SIMD4<Float>
    public var index: SIMD4<UInt8>

    public init(share: SIMD4<Float>, index: SIMD4<UInt8>) {
        self.share = share
        self.index = index
    }

    /// The most carriers one vertex has a share of.
    public static let most = 4
    /// No share of any carrier.
    public static let none = CarriedShare(share: .zero, index: .zero)
}

/// A surface in depth: triangles over vertices in the surface's own space, each vertex with the surface's normal
/// there, its address on the surface, `(along, around)`, which a pattern is laid by, and where it lies on the surface
/// in px (`lay`) and how the surface bends there (`bend`), which a pattern computed in the lit finish reads. It never
/// changes once made, so its vertices go to the GPU once a device and every picture after reads the same buffers: a
/// surface that turns is the same mesh under another place.
public final class SurfaceMesh {
    package let positions: [SIMD3<Float>]
    package let normals: [SIMD3<Float>]
    /// Each vertex's address on its loft, `along` a share and `around` in degrees; zeros where the surface has none.
    package let addresses: [SIMD2<Float>]
    /// How far each vertex stands below the surface its loft's rings give, in the loft's `hollow`s, which a row that
    /// tones hollows steps its tones by; nil where the surface has none, which is every vertex at 0.
    package let sunk: [Float]?
    /// Each vertex's shares of the carriers its surface carries regions by; nil where the surface carries none.
    package let carried: [CarriedShare]?
    /// Each vertex's share of the hemisphere about its normal that its use's surfaces leave open within a reach
    /// (`Occlusion.open`), 1 wholly open, which a lit row darkens its light by; nil where none was cast, which is
    /// every vertex open.
    package let openShare: [Float]?
    /// Each vertex's two lengths on the surface at rest, in px of the surface's own space: round its ring from the
    /// seam and down its column from the first ring on a loft, the path's own x and y on a slab's faces and the
    /// length round and the depth from the front face on its walls. A host's at their address for a shell and a
    /// relief. A cage's chart place where it has a chart (`CageChart`). Nil where the surface has none to give, a cage
    /// with no chart, which is every vertex at 0.
    package let lay: [SIMD2<Float>]?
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
    private var uploadedShares: (device: ObjectIdentifier, shares: MTLBuffer)?
    private var located: ChartLocator??
    private var widest: Float??

    /// Where places on its chart lie on it (`ChartLocator`), made the first time it is asked for; nil for a surface
    /// with no chart.
    package var chartLocator: ChartLocator? {
        lock.lock()
        defer { lock.unlock() }
        if let located { return located }
        let made = ChartLocator(self)
        located = .some(made)
        return made
    }

    /// The length of its widest ring round, in px of its lay: the most a vertex at 360° lies round its ring, so a
    /// closed loft's; nil for a surface with no ring closed on a vertex at 360°, a slab's, a cage's or one with no
    /// lay. Worked out the first time it is asked for.
    package var widestRound: Float? {
        lock.lock()
        defer { lock.unlock() }
        if let widest { return widest }
        var most: Float?
        if let lay {
            for k in addresses.indices where addresses[k].y == 360 { most = max(most ?? 0, lay[k].x) }
        }
        widest = .some(most)
        return most
    }

    package init(positions: [SIMD3<Float>], normals: [SIMD3<Float>], indices: [UInt32], addresses: [SIMD2<Float>]? = nil, sunk: [Float]? = nil,
                 carried: [CarriedShare]? = nil, openShare: [Float]? = nil, lay: [SIMD2<Float>]? = nil, bend: [Float]? = nil) {
        precondition(positions.count == normals.count, "a surface has one normal a vertex")
        precondition(addresses.map { $0.count == positions.count } ?? true, "a surface has one address a vertex")
        precondition(sunk.map { $0.count == positions.count } ?? true, "a surface has one depth a vertex")
        precondition(carried.map { $0.count == positions.count } ?? true, "a surface has one share of its carriers a vertex")
        precondition(openShare.map { $0.count == positions.count } ?? true, "a surface has one open share a vertex")
        precondition(lay.map { $0.count == positions.count } ?? true, "a surface has one lay a vertex")
        precondition(bend.map { $0.count == positions.count } ?? true, "a surface has one bend a vertex")
        self.lay = lay
        self.givenBend = bend
        self.openShare = openShare
        self.sunk = sunk
        self.carried = carried
        self.positions = positions
        self.normals = normals
        self.addresses = addresses ?? Array(repeating: .zero, count: positions.count)
        self.indices = indices
        // The least box holding every vertex, found in one pass with nothing laid out: a surface stood again for a
        // frame is made here in every frame.
        if var lo = positions.first {
            var hi = lo
            positions.withUnsafeBufferPointer { all in
                for p in all {
                    lo = simd_min(lo, p)
                    hi = simd_max(hi, p)
                }
            }
            bounds = Box3(Point3(Double(lo.x), Double(lo.y), Double(lo.z)), Point3(Double(hi.x), Double(hi.y), Double(hi.z)))
        } else {
            bounds = Box3(.origin, .origin)
        }
        Self.counter.lock.lock()
        Self.counter.next += 1
        id = Self.counter.next
        Self.counter.lock.unlock()
    }

    /// The bytes of a vertex as the shaders read it: its place and its normal, each three floats, then its address,
    /// two, how far it is sunk, one, its open share, one, its lay, two, and its bend, one.
    package static let vertexStride = 52

    /// The bend a maker handed in, or nil for one worked out from the triangles when first asked.
    private let givenBend: [Float]?
    private var workedBend: [Float]?

    /// Each vertex's signed mean curvature at rest, in 1 over px of the surface's own space: positive where the
    /// surface is convex, as a ball's outside is, negative where it is hollow and 0 where it is flat. Handed in by a
    /// surface made from another at rest (`opened`, a risen loft, a joined cage), else worked out from the
    /// triangles once when first asked and kept (`SurfaceBend.worked`).
    package var bend: [Float] {
        if let givenBend { return givenBend }
        lock.lock()
        defer { lock.unlock() }
        if let workedBend { return workedBend }
        let worked = SurfaceBend.worked(positions: positions, normals: normals, indices: indices)
        workedBend = worked
        return worked
    }

    /// The same surface with each vertex's open share: a mesh of its own, since a mesh never changes once made.
    package func opened(_ share: [Float]) -> SurfaceMesh {
        SurfaceMesh(positions: positions, normals: normals, indices: indices, addresses: addresses, sunk: sunk,
                    carried: carried, openShare: share, lay: lay, bend: bend)
    }

    /// The surface's vertices, interleaved, and its indices, as buffers on `device`: made the first time a device
    /// asks and kept.
    package func buffers(on device: MTLDevice) throws -> (vertices: MTLBuffer, indices: MTLBuffer) {
        let bend = self.bend
        lock.lock()
        defer { lock.unlock() }
        if let uploaded, uploaded.device == ObjectIdentifier(device) { return (uploaded.vertices, uploaded.indices) }
        var interleaved: [Float] = []
        interleaved.reserveCapacity(positions.count * 13)
        for k in positions.indices {
            let p = positions[k], n = normals[k], a = addresses[k], l = lay?[k] ?? .zero
            interleaved += [p.x, p.y, p.z, n.x, n.y, n.z, a.x, a.y, sunk?[k] ?? 0, openShare?[k] ?? 1, l.x, l.y, bend[k]]
        }
        guard !interleaved.isEmpty, !indices.isEmpty,
              let vertices = interleaved.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }),
              let indexBuffer = indices.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
            throw LivenError("the GPU painter could not make a surface's buffers")
        }
        uploaded = (ObjectIdentifier(device), vertices, indexBuffer)
        return (vertices, indexBuffer)
    }

    /// The bytes of a vertex's shares as the carried shader reads them: four floats, then four carrier indices.
    package static let shareStride = 20

    /// The surface's shares of its carriers, packed `shareStride` bytes a vertex, as a buffer on `device`: made the
    /// first time a device asks and kept beside the vertices; nil where the surface keeps no shares.
    package func carriedBuffer(on device: MTLDevice) throws -> MTLBuffer? {
        guard let carried, !carried.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        if let uploadedShares, uploadedShares.device == ObjectIdentifier(device) { return uploadedShares.shares }
        var bytes = [UInt8](repeating: 0, count: carried.count * Self.shareStride)
        bytes.withUnsafeMutableBytes { raw in
            for (k, c) in carried.enumerated() {
                let at = k * Self.shareStride
                for j in 0..<4 {
                    raw.storeBytes(of: c.share[j], toByteOffset: at + 4 * j, as: Float.self)
                    raw.storeBytes(of: c.index[j], toByteOffset: at + 16 + j, as: UInt8.self)
                }
            }
        }
        guard let shares = bytes.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
            throw LivenError("the GPU painter could not make a surface's shares")
        }
        uploadedShares = (ObjectIdentifier(device), shares)
        return shares
    }
}

/// Surfaces painted under one row joined into one mesh, so they are one draw: made the first time a list of meshes is
/// asked for and kept by their ids, which no other mesh shares. A list of resting surfaces is the same list in every
/// picture, so it is joined once; past `most` lists the joins kept are dropped and made again as they are asked.
package final class SurfaceJoins {
    package static let shared = SurfaceJoins()
    /// The most joins kept at once.
    package static let most = 1024

    private let lock = NSLock()
    private var joins: [[UInt64]: SurfaceMesh] = [:]
    /// The vertices the joins kept hold, and the most they may: a surface made anew in every frame, a rising
    /// relief's or moving art's, is joined anew in every frame, and its joins are dropped long before `most` of them.
    private var held = 0
    static let mostVertices = 8_000_000

    /// `meshes` as one mesh, their vertices one after another and each one's indices moved past those before it.
    package func joined(_ meshes: [SurfaceMesh]) -> SurfaceMesh {
        if meshes.count == 1 { return meshes[0] }
        let key = meshes.map(\.id)
        lock.lock()
        if let kept = joins[key] {
            lock.unlock()
            return kept
        }
        lock.unlock()
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], addresses: [SIMD2<Float>] = [], indices: [UInt32] = []
        var sunk: [Float] = [], open: [Float] = []
        var lay: [SIMD2<Float>] = [], bend: [Float] = []
        let anySunk = meshes.contains { $0.sunk != nil }, anyOpen = meshes.contains { $0.openShare != nil }, anyLay = meshes.contains { $0.lay != nil }
        positions.reserveCapacity(meshes.reduce(0) { $0 + $1.positions.count })
        normals.reserveCapacity(positions.capacity)
        addresses.reserveCapacity(positions.capacity)
        indices.reserveCapacity(meshes.reduce(0) { $0 + $1.indices.count })
        for mesh in meshes {
            let base = UInt32(positions.count)
            positions += mesh.positions
            normals += mesh.normals
            addresses += mesh.addresses
            if anySunk { sunk += mesh.sunk ?? [Float](repeating: 0, count: mesh.positions.count) }
            if anyOpen { open += mesh.openShare ?? [Float](repeating: 1, count: mesh.positions.count) }
            if anyLay { lay += mesh.lay ?? [SIMD2<Float>](repeating: .zero, count: mesh.positions.count) }
            bend += mesh.bend
            indices += mesh.indices.map { $0 + base }
        }
        let made = SurfaceMesh(positions: positions, normals: normals, indices: indices, addresses: addresses, sunk: anySunk ? sunk : nil, openShare: anyOpen ? open : nil,
                               lay: anyLay ? lay : nil, bend: bend)
        lock.lock()
        defer { lock.unlock() }
        if let kept = joins[key] { return kept }
        if joins.count >= Self.most || held + made.positions.count > Self.mostVertices {
            joins = [:]
            held = 0
        }
        joins[key] = made
        held += made.positions.count
        return made
    }
}

/// How a surface is pressed on a floor as it is painted, worked on each vertex where it stands in the surface's own
/// space after its bones, by the vertex shader and by `pressed` alike: the surface is lowered by `give`, a vertex
/// that would then be below the floor is laid on it, and one within `band` over the floor moves out along the level
/// part of its normal by `share` of `give`, falling smoothly to nothing at the band's top. Its normals are left as
/// they were. The surface is taken to stand in the world by a turn and one scale.
package struct SurfacePress: Equatable {
    /// The floor in the surface's own space, after its bones: `xyz · p + w` is a point's height over it, in the
    /// units `give` and `band` are in.
    package var floor: SIMD4<Double>
    /// How far the surface is lowered onto the floor.
    package var give: Double
    /// How high over the floor it bulges.
    package var band: Double
    /// The share of `give` a vertex on the floor whose normal is level moves out by.
    package var share: Double

    package init(floor: SIMD4<Double>, give: Double, band: Double, share: Double) {
        self.floor = floor
        self.give = give
        self.band = band
        self.share = share
    }

    /// A point's height over the floor.
    package func height(_ p: SIMD3<Double>) -> Double { simd_dot(SIMD3(floor.x, floor.y, floor.z), p) + floor.w }

    /// Where the vertex at `p` with `normal` stands once pressed.
    package func pressed(_ p: SIMD3<Double>, normal: SIMD3<Double>) -> SIMD3<Double> {
        let f = SIMD3(floor.x, floor.y, floor.z), s2 = simd_dot(f, f)
        guard give > 0, s2 > 0 else { return p }
        let was = height(p), laid = max(was - give, 0)
        var q = p + f / s2 * (laid - was)
        let c = band > 0 ? 1 - min(max(laid / band, 0), 1) : 0
        let level = normal - f * (simd_dot(normal, f) / s2)
        q += level * (share * give * c * c * (3 - 2 * c) / s2.squareRoot())
        return q
    }
}

/// How a surface is painted in one picture: its color and, toned, its shade and any deeper tones, the light it is
/// stepped by, a cap of shine and a pattern laid by address, how its normals reach the world, and the band of
/// surfaces that settle among themselves by depth in a flat picture. Made with none of the ramp, the shine or the
/// pattern, it paints a surface in its color and its shade alone, as every surface was painted before them.
public struct SurfacePaint {
    package var color: CGColor
    /// The tone painted where the surface faces from the light; nil for one tone.
    package var shade: CGColor?
    /// The surface is its color where its normal's dot with the light is past this, and its shade elsewhere.
    package var threshold: Double
    /// The tones past the shade, each deeper, at most three: a toned surface paints `2 + deeper.count` tones, its
    /// first edge at `threshold` and the rest spread evenly from there to the side turned fully from the light.
    package var deeper: [CGColor]
    /// The tones blended into one another across the facing rather than stepped.
    package var smooth: Bool
    /// A stepped cap where the surface most faces the light, painted over every tone and the pattern; nil for none.
    package var shine: Shine?
    /// A second color laid by the surface's address in its own tones; nil for none.
    package var pattern: Pattern?
    /// Flat art laid on another surface: painted over that surface, writing no depth, in its color alone or, with a
    /// shade, stepped by the light as the surface it lies on is.
    package var art: Bool
    /// For art, the surfaces it lies on, which the painter marks it by: its mesh's, and over a shell the shell's and
    /// the shell's host's, their union. Each is placed, bent, carried and pressed as the art's own row is. Empty for
    /// a surface that is no art.
    package var host: [SurfaceMesh] = []
    /// For art, the shapes the first of `host` moves between, whose `base` is that mesh, and each one's amount this
    /// frame, so it is marked where it is painted; nil for a host painted as its mesh stands.
    package var hostMorph: SurfaceMorph?
    package var hostAmounts: [Float] = []
    /// The surface's own space to the world, by whose inverse transpose its normals reach the world.
    package var toWorld: Transform3
    /// The unit way toward the light in the world.
    package var light: Direction3
    /// In a flat picture, surfaces of one band settle what hides what among themselves by depth, and bands are
    /// painted in the order their first surface is. A picture seen through a camera reads none of it.
    package var band: Int
    /// The bones it bends by, its vertices carried by their `along` in the vertex shader; nil, or bones all at
    /// rest, for a surface painted as it was lofted.
    package var bones: SurfaceBones?
    /// A plane in the surface's own space, after its bones, past which none of it is painted: a point `p` with
    /// `xyz · p + w` above 0 is left out. Nil paints it whole.
    package var cut: SIMD4<Double>?
    /// How it is pressed on a floor, its vertices moved as it is painted; nil for one that is not.
    package var press: SurfacePress?
    /// The color its back faces are painted, seen through a hole in it; nil paints them as its front is.
    package var inside: CGColor?
    /// How many of the last of `deeper` are for hollows alone: tones the light never steps the surface to, which a
    /// vertex sunk below its loft's ringed surface is stepped on into, one for each of the loft's `hollow`s it is
    /// sunk (`SurfaceMesh.sunk`). 0 tones no hollow, and paints the surface as it always was.
    package var hollow = 0
    /// How many steps down its ramp every sample starts: 0 paints each where its facing puts it, 1 each a tone deeper,
    /// held to the last tone the light steps it through. A sample in the cap of shine is shine still.
    package var toneStart = 0
    /// How many steps deeper a toned sample is painted where another surface stands between it and the scene's light,
    /// read from the light's picture as the lit finish's cast shade is but hard-edged, held to the last tone the light
    /// steps it through and faded out toward its terminator; 0, the default, reads no cast shade and asks for no
    /// light's picture.
    package var shaded = 0
    /// The lit finish: the surface painted smooth in linear light from its one color, by a wrapped diffuse term, its
    /// light's sky, a highlight from the eye and a scatter at the terminator, its shade, deeper tones, shine and
    /// hollows read nowhere. Nil paints it in its tones.
    package var lit: Lit?
    /// Whether it shades the lit surfaces behind it from the scene's light: every surface does but art, which lies on
    /// its host, and a shadow laid on a floor. One drawn at less than its whole opacity casts as much shade as it is
    /// opaque (`LightShade`).
    package var casts = true
    /// The shapes it moves between, baked (`SurfaceMorph`), whose `base` is the mesh it is painted with; nil for a
    /// surface painted as its mesh stands.
    package var morph: SurfaceMorph?
    /// Each shape's amount this frame, one a shape of `morph`; read only where there is a morph.
    package var amounts: [Float] = []
    /// The line drawn where this surface ends in front of another or crosses one (`EdgeLine`), found in the picture
    /// as painted; nil asks for none. Read only in a picture seen through a camera.
    package var edgeLine: EdgeLine?

    /// A line found in the painted picture where neighboring pixels are different surfaces: at a step in depth
    /// outside the nearer surface's outline, its whole width, and at a crossing centered on it.
    package struct EdgeLine: Equatable {
        /// Its width, in the world's lengths: the picture's pixels it covers fall as the surface stands farther.
        package var width: Double
        /// Its color; nil for the surface's own deepest tone.
        package var color: CGColor?
        /// Drawn at every boundary, rather than only where the picture is the same tone on its two sides.
        package var always: Bool
        /// Drawn against anything, the ground included, rather than only against another surface of its own group.
        package var outline: Bool

        package init(width: Double, color: CGColor? = nil, always: Bool = false, outline: Bool = false) {
            self.width = width
            self.color = color
            self.always = always
            self.outline = outline
        }
    }

    /// Whether the surface is one a picture that draws a line numbers: every surface but art, which is its host's,
    /// and a shadow laid on a floor, which is no surface of a thing.
    package var numbered: Bool { !art && casts }

    /// The box that holds the surface as drawn: its morph's at its amounts where it has one, else its mesh's.
    package func drawnBounds(of mesh: SurfaceMesh) -> Box3 {
        morph?.bounds(amounts: amounts) ?? mesh.bounds
    }

    package init(color: CGColor, shade: CGColor? = nil, threshold: Double = 0, deeper: [CGColor] = [], smooth: Bool = false,
                 shine: Shine? = nil, pattern: Pattern? = nil, art: Bool = false, toWorld: Transform3 = .identity,
                 light: Direction3 = Direction3(0, 0, 1), band: Int = 0, bones: SurfaceBones? = nil, cut: SIMD4<Double>? = nil,
                 press: SurfacePress? = nil, inside: CGColor? = nil) {
        self.color = color
        self.shade = shade
        self.threshold = threshold
        self.deeper = deeper
        self.smooth = smooth
        self.shine = shine
        self.pattern = pattern
        self.art = art
        self.toWorld = toWorld
        self.light = light
        self.band = band
        self.bones = bones
        self.cut = cut
        self.press = press
        self.inside = inside
    }

    /// The most tones a surface is painted in: its color, its shade and ten deeper.
    package static let mostTones = 12

    /// The tones a mesh of `tones` that tones its hollows holds, those past its own its hollows': five for a mesh of
    /// five tones or fewer, as every hollow mesh held while five was the most, and every tone a surface holds for one
    /// of more, so no mesh that toned its hollows before steps them any deeper.
    package static func hollowRamp(tones: Int) -> Int { tones <= 5 ? 5 : mostTones }

    /// A surface's lit finish: how it takes its light where it is painted smooth rather than stepped.
    package struct Lit {
        /// How broad its highlight is, from 0, a pin, to 1, as broad as the side facing the light.
        package var size: Double
        /// How bright its highlight is at its middle, from 0, none, to 1.
        package var strength: Double
        /// How much its terminator is widened and tinted toward `scatterColor`, from 0, none, to 1.
        package var scatter: Double
        /// The tint of the scatter; nil for none.
        package var scatterColor: CGColor?
        /// The sky that fills its side turned from the light, and how much of it does.
        package var sky: CGColor
        package var ambient: Double
        /// How far its diffuse light and sky are darkened by its vertices' open shares (`SurfaceMesh.openShare`), from
        /// 0, not at all, to 1, by the whole of what is closed.
        package var occlusion: Double
        /// How wide the edge of the shade another surface casts on it is, in the world's length; 0 is hard.
        package var soft: Double
        /// The angle the main light's source subtends, degrees: its highlight is widened and softened by the spread
        /// of half ways the source sends, 0, a point, leaving it as it was.
        package var lightSize: Double = 0
        /// How many bands its light is stepped into, for a lo-fi look: 0 paints it smooth, else 2 or more, evenly
        /// spaced in the encoded tone, the highlight stepped with them. `bandSoft` dials each step's edge from 0, hard
        /// but for a pixel's blend, to 1, the smooth light again.
        package var bands: Int = 0
        package var bandSoft: Double = 0
        /// The scene's fill lights, any number, each adding its own diffuse and highlight to the main light's. They
        /// cast no shade: only the main light has a picture of what stands in its way.
        package var fills: [FillLight] = []
        /// How much its color is varied by blotches, from 0, none, to 1, and their size; and by streaks, and their
        /// length, each in the length of its surface's own space at rest, where the noise is read so it sticks.
        package var mottle: Double = 0
        package var mottleSize: Double = 1
        package var grain: Double = 0
        package var grainSize: Double = 1
        /// The way its streaks run in its surface's own space, one way for the whole surface; nil gives them none,
        /// so they are drawn as fine blotches.
        package var grainWay: Direction3? = nil
        /// The noise's seed, so two surfaces of one color do not wear one pattern.
        package var seed: UInt32 = 0
        /// Its surface's own space at rest to its member's: the rest skeleton's place of its part, every turn none,
        /// and a slab's place in that part. What a pattern placed in space is read in.
        package var restToMember: Transform3 = .identity
        /// How much light it takes where it turns edge-on to the eye, from 0, none, to 1, and its tint; nil is white.
        package var sheen: Double = 0
        package var sheenColor: CGColor? = nil
        /// How bright a tight second highlight over its own is, from 0, none, to 1.
        package var wet: Double = 0
        /// Its pattern, worked out at every point painted; nil for none.
        package var pattern: PatternPaint? = nil
        /// How far its highlight is drawn out across its way, the pattern's or else its grain's, after Ashikhmin and
        /// Shirley, from 0, round, to 1.
        package var anisotropy: Double = 0
        /// Its clear coat: a smooth highlight over its own, lit by its unbumped normal and weighted by Fresnel, from 0,
        /// none, to 1, and how broad it is, 0 a pin and 1 as broad as the side facing the light.
        package var coat: Double = 0
        package var coatSize: Double = 0
        /// How much its highlight grows toward grazing by Schlick's Fresnel, from 0, not at all, to 1.
        package var fresnel: Double = 0
        /// How much of the sky above and the ground below it reflects, weighted by Fresnel and blurred by its
        /// highlight's size, from 0, none, to 1.
        package var reflection: Double = 0
        /// How worn it is where it stands proud and how much grime its hollows hold, from 0, none, to 1, and the tone a
        /// worn place eases toward; nil lifts its own color.
        package var wear: Double = 0
        package var wearColor: CGColor? = nil
        /// The surround's panels, any number, which `reflection` reads along its reflected ray beside the sky and the
        /// ground, and, where there is one or more, the coat reads too. None leaves both as they were.
        package var panels: [Panel] = []
        /// The tone curve's shoulder, 0 to 1, laid on once as its color is encoded: light past its knee rolls toward
        /// white rather than clipping. 0, the default, lays none.
        package var tone: Double = 0

        /// A panel of the surround: the unit way toward its middle in the world, the angles it subtends across and up,
        /// degrees, how bright it is in linear light and its color.
        package struct Panel: Equatable {
            package var toward: Direction3
            package var width: Double
            package var height: Double
            package var brightness: Double
            package var color: CGColor

            package init(toward: Direction3, width: Double, height: Double, brightness: Double, color: CGColor) {
                self.toward = toward
                self.width = width
                self.height = height
                self.brightness = brightness
                self.color = color
            }
        }

        /// A light beside the main one: the unit way toward it in the world, its color, and how strong it is, from 0,
        /// none, to 1, as strong as the main light.
        package struct FillLight: Equatable {
            package var toward: Direction3
            package var color: CGColor
            package var amount: Double
            /// The angle its source subtends, degrees, as the main light's `lightSize` is.
            package var size: Double

            package init(toward: Direction3, color: CGColor, amount: Double, size: Double = 0) {
                self.toward = toward
                self.color = color
                self.amount = amount
                self.size = size
            }
        }

        package init(size: Double, strength: Double, scatter: Double = 0, scatterColor: CGColor? = nil, sky: CGColor, ambient: Double,
                     occlusion: Double = 0, soft: Double = 0, bands: Int = 0, bandSoft: Double = 0, fills: [FillLight] = []) {
            self.fills = fills
            self.bands = bands
            self.bandSoft = bandSoft
            self.occlusion = occlusion
            self.size = size
            self.strength = strength
            self.scatter = scatter
            self.scatterColor = scatterColor
            self.sky = sky
            self.ambient = ambient
            self.soft = soft
        }
    }

    /// A cap of shine: painted in `color` where the surface's normal is within `width` of a quarter turn of the
    /// light, so 0 paints none and 1 the whole side facing it.
    package struct Shine {
        package var color: CGColor
        package var width: Double

        package init(color: CGColor, width: Double) {
            self.color = color
            self.width = width
        }

        /// The dot with the light past which the cap is painted.
        package var edge: Double { cos(min(max(width, 0), 1) * .pi / 2) }
    }

    /// A pattern laid by address: `count` stripes of its color running along the axis, `count` bands ringing it, or
    /// checks of both, each as wide as the gap beside it, slid round by `turn` degrees. `ramp` is its color and its
    /// deeper tones, as many as the surface it lies on paints.
    package struct Pattern {
        package enum Kind: UInt32 {
            case stripes = 1, bands = 2, checks = 3
        }

        package var kind: Kind
        package var count: Int
        package var turn: Double
        package var ramp: [CGColor]

        package init(kind: Kind, count: Int, turn: Double = 0, ramp: [CGColor]) {
            self.kind = kind
            self.count = count
            self.turn = turn
            self.ramp = ramp
        }
    }
}

/// The surfaces a process makes, shared by everything that asks for an equal one, and how many it has made: a
/// picture reads the count before and after it is painted, so a turning surface is seen to make none.
///
/// It holds at most its cap in bytes, every byte it keeps counted: each mesh, each loft's tables, each spec its key
/// holds and each key itself. An art's key holds a digest of its triangles rather than the triangles, so a key costs
/// the same whatever the art's size. Past the cap, the least recently used of both kinds go until it is an eighth
/// under.
package final class SurfaceCache {
    package static let shared = SurfaceCache()

    private struct Entry {
        var loft: Loft
        var mesh: SurfaceMesh
        var size: Int
        var used: UInt64
    }

    /// Art lifted onto a surface, by the surface's spec, the address, a digest of the art's triangles and the stray it
    /// is cut within.
    private struct ArtKey: Hashable {
        var spec: LoftSpec
        var address: SurfaceAddress
        var digest: TriangleDigest
        var tolerance: Double
        /// The shell the art lies on, where it lies on one: art on a shell and on its bare host are two.
        var shell: ShellSpec? = nil
    }

    private struct Art {
        var mesh: SurfaceMesh
        var size: Int
        var used: UInt64
    }

    private let lock = NSLock()
    private var count = 0
    private let cap: Int
    private var entries: [LoftSpec: Entry] = [:]
    /// What is being made now, so that a second thread asking for the same thing waits for the first one's rather
    /// than making it again: a picture's surfaces are made across the cores, and uses that share one ask together.
    private let flight = NSCondition()
    private var makingLofts: Set<LoftSpec> = []
    private var makingArts: Set<ArtKey> = []
    private var arts: [ArtKey: Art] = [:]
    /// Each slab cut from a path, by its spec.
    private var slabs: [ExtrusionSpec: (mesh: SurfaceMesh, size: Int, used: UInt64)] = [:]
    /// Flat art laid on a slab's face, by a digest of its triangles and the depth of the face it lies on.
    private struct FaceKey: Hashable {
        var digest: TriangleDigest
        var z: Double
    }
    private var faces: [FaceKey: Art] = [:]
    /// Flat art laid on a surface by its chart, by the surface's id, the chart place it is laid about, a digest of its
    /// triangles and the stray it is cut within.
    private struct ChartArtKey: Hashable {
        var surface: UInt64
        var x: Double, y: Double
        var digest: TriangleDigest
        var tolerance: Double
    }
    private var chartArts: [ChartArtKey: Art] = [:]
    /// A shell made on a surface, by the surface's spec and the shell's.
    private struct ShellKey: Hashable {
        var host: LoftSpec
        var shell: ShellSpec
    }
    private var shells: [ShellKey: (shell: Shell, size: Int, used: UInt64)] = [:]
    /// A wrap's rings, by its key, and the keys being worked out now.
    private var wraps: [WrapKey: (result: Wrap.Result, size: Int, used: UInt64)] = [:]
    private var makingWraps: Set<WrapKey> = []
    /// A landing's points, by its key, and the keys being worked out now.
    private var landings: [LandingKey: (points: [SIMD3<Double>], size: Int, used: UInt64)] = [:]
    private var makingLandings: Set<LandingKey> = []
    private var sheetCasts: [SheetCastKey: (result: SheetCast.Result, size: Int, used: UInt64)] = [:]
    private var makingSheetCasts: Set<SheetCastKey> = []
    /// A surface's open shares, by its key, and the keys being cast now.
    private var opens: [OcclusionKey: (shares: [Float], size: Int, used: UInt64)] = [:]
    private var makingOpens: Set<OcclusionKey> = []
    /// Art given its host's open shares, by the art's id and its host's (`Occlusion.carried`), and each such host's
    /// caster for finding the nearest point of it; both kept by count, since ids are never handed out twice.
    private struct CarriedOpenKey: Hashable {
        var art: UInt64
        var host: UInt64
    }
    private var carriedOpens: [CarriedOpenKey: SurfaceMesh] = [:]
    private var hostCasters: [UInt64: MeshRays] = [:]
    private static let carriedOpensMost = 1024
    private static let hostCastersMost = 8
    /// A cage's subdivision and limit laid out as a surface, by its arrangement, creases and level.
    private struct CageKey: Hashable {
        var arrangement: Cage.Arrangement
        var levels: Int
        var chart: CageChart?
    }
    private var cageSurfaces: [CageKey: (surface: CageSurface, size: Int, used: UInt64)] = [:]
    /// A cage's mesh, by its surface's key and a digest of its points and of its shares, where it has any, and the
    /// joins its normals are blended by, where it has any.
    private struct CageMeshKey: Hashable {
        var cage: CageKey
        var points: SurfaceDigest
        var shares: SurfaceDigest?
        var joining: CageJoining?
    }
    private var cageMeshes: [CageMeshKey: (mesh: SurfaceMesh, size: Int, used: UInt64)] = [:]
    /// A cage's pull toward the surfaces it is joined to at one level, by the level's key and the joining.
    private struct CagePullKey: Hashable {
        var cage: CageKey
        var joining: CageJoining
    }
    private var cagePulls: [CagePullKey: (pull: CagePull, size: Int, used: UInt64)] = [:]
    /// A cage's shapes, by what makes them less the level its caller asks at: its arrangement and digests of its base
    /// points, its shapes and its shares. Made once by its caller and kept, so a frame's ask hashes no points: its hash
    /// is worked out when it is made, and two keys whose arrangements share storage compare at once.
    package struct MorphKey: Hashable, Sendable {
        let arrangement: Cage.Arrangement
        let points: SurfaceDigest
        let shapes: SurfaceDigest
        let shares: SurfaceDigest?
        private let hashed: Int

        let chart: CageChart?

        package init(cage: Cage, shapes: [[SIMD3<Double>]], shares: [CarriedShare]?, chart: CageChart? = nil) {
            arrangement = cage.arrangement
            points = SurfaceDigest(positions: cage.points.map(\.vector), indices: [])
            self.shapes = SurfaceDigest(positions: shapes.flatMap { $0 }, indices: [UInt32(shapes.count)])
            self.shares = shares.map(SurfaceCache.digest(of:))
            self.chart = chart
            var h = Hasher()
            h.combine(arrangement)
            h.combine(points)
            h.combine(self.shapes)
            h.combine(self.shares)
            h.combine(chart)
            hashed = h.finalize()
        }

        package func hash(into hasher: inout Hasher) { hasher.combine(hashed) }
        package static func == (a: MorphKey, b: MorphKey) -> Bool {
            a.hashed == b.hashed && a.points == b.points && a.shapes == b.shapes && a.shares == b.shares && a.chart == b.chart
                && a.arrangement == b.arrangement
        }
    }
    private struct LeveledMorphKey: Hashable {
        var key: MorphKey
        var levels: Int
    }
    private var morphs: [LeveledMorphKey: (morph: SurfaceMorph, size: Int, used: UInt64)] = [:]
    private var morphsLaid = 0
    private var cageSurfacesLaid = 0
    private var loftHeld = 0
    private var artHeld = 0
    private var tick: UInt64 = 0

    /// A cache that holds at most `cap` bytes: a quarter of a gigabyte for the process's own.
    package init(cap: Int = 1 << 28) {
        self.cap = max(0, cap)
    }

    /// How many surfaces this cache has made since it was.
    package var made: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }

    /// The bytes the cache holds, lofts and art together, keys counted.
    package var heldBytes: Int {
        lock.lock()
        defer { lock.unlock() }
        return loftHeld + artHeld
    }

    /// The bytes the cache's lifted art holds, keys counted.
    package var artHeldBytes: Int {
        lock.lock()
        defer { lock.unlock() }
        return artHeld
    }

    /// How many cage surfaces, subdivisions and limits laid out, this cache has made since it was; a cage whose
    /// points move asks for none.
    package var cageSurfacesMade: Int {
        lock.lock()
        defer { lock.unlock() }
        return cageSurfacesLaid
    }

    static func bytes(of mesh: SurfaceMesh) -> Int {
        mesh.positions.count * (2 * MemoryLayout<SIMD3<Float>>.stride + MemoryLayout<SIMD2<Float>>.stride) + mesh.indices.count * MemoryLayout<UInt32>.stride
            + (mesh.carried?.count ?? 0) * MemoryLayout<CarriedShare>.stride
    }

    static func bytes(of spec: ExtrusionSpec) -> Int {
        MemoryLayout<ExtrusionSpec>.stride + spec.elements.count * MemoryLayout<ExtrusionSpec.Element>.stride
    }

    static func bytes(of spec: ShellSpec) -> Int {
        MemoryLayout<ShellSpec>.stride + spec.elements.count * MemoryLayout<ExtrusionSpec.Element>.stride + spec.swells.count * MemoryLayout<ShellSpec.Swell>.stride
    }

    static func bytes(of spec: LoftSpec) -> Int {
        var n = MemoryLayout<LoftSpec>.stride + spec.axis.count * MemoryLayout<Point3>.stride + spec.stations.count * MemoryLayout<LoftSpec.Station>.stride
        for station in spec.stations { if case .radii(let r) = station.ring { n += r.count * MemoryLayout<Double>.stride } }
        if let free = spec.free { n += free.points.points.count * MemoryLayout<SIMD3<Double>>.stride }
        for relief in spec.reliefs { n += relief.heldBytes }
        for region in spec.carried { n += region.heldBytes }
        return n
    }

    /// Art lifted onto `loft` at `address` (`SurfaceArt.lift`). Art at rest is asked with `keep`: made the first time
    /// and shared after, so art that rests on a surface that turns is lifted once. Art that moves is lifted for the
    /// asking and stored nowhere, since a frame that moves it asks for triangles no other frame will.
    package func art(triangles: [SIMD2<Float>], on loft: Loft, at address: SurfaceAddress, tolerance: Double, keep: Bool, over shell: Shell? = nil) -> SurfaceMesh {
        guard keep else {
            let mesh = SurfaceArt.lift(triangles: triangles, loft: loft, at: address, tolerance: tolerance, over: shell)
            lock.lock()
            count += 1
            lock.unlock()
            return mesh
        }
        let key = ArtKey(spec: loft.spec, address: address, digest: TriangleDigest(triangles), tolerance: tolerance, shell: shell?.spec)
        flight.lock()
        while makingArts.contains(key) { flight.wait() }
        lock.lock()
        tick += 1
        if let kept = arts[key] {
            arts[key]!.used = tick
            lock.unlock()
            flight.unlock()
            return kept.mesh
        }
        lock.unlock()
        makingArts.insert(key)
        flight.unlock()
        defer {
            flight.lock()
            makingArts.remove(key)
            flight.broadcast()
            flight.unlock()
        }
        let mesh = SurfaceArt.lift(triangles: triangles, loft: loft, at: address, tolerance: tolerance, over: shell)
        let size = Self.bytes(of: mesh) + MemoryLayout<ArtKey>.stride + Self.bytes(of: loft.spec) + (shell.map { Self.bytes(of: $0.spec) } ?? 0)
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = arts[key] { return kept.mesh }
        guard size <= cap else { return mesh }
        tick += 1
        arts[key] = Art(mesh: mesh, size: size, used: tick)
        artHeld += size
        trim()
        return mesh
    }

    /// The loft of a spec and its mesh, lofted the first time the spec is asked for and shared after: every use whose
    /// rings fill to the same numbers draws one mesh.
    package func mesh(for spec: LoftSpec) throws -> (Loft, SurfaceMesh) {
        flight.lock()
        while makingLofts.contains(spec) { flight.wait() }
        lock.lock()
        tick += 1
        if let kept = entries[spec] {
            entries[spec]!.used = tick
            lock.unlock()
            flight.unlock()
            return (kept.loft, kept.mesh)
        }
        lock.unlock()
        makingLofts.insert(spec)
        flight.unlock()
        defer {
            flight.lock()
            makingLofts.remove(spec)
            flight.broadcast()
            flight.unlock()
        }
        let loft = try Loft(spec)
        let mesh = loft.mesh()
        let size = Self.bytes(of: mesh) + loft.heldBytes + 2 * Self.bytes(of: spec)
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = entries[spec] { return (kept.loft, kept.mesh) }
        guard size <= cap else { return (loft, mesh) }
        tick += 1
        entries[spec] = Entry(loft: loft, mesh: mesh, size: size, used: tick)
        loftHeld += size
        trim()
        return (loft, mesh)
    }

    /// Flat art laid on a slab's face at depth `z` (`ExtrusionSpec.faceArt`). Art at rest is asked with `keep`:
    /// made the first time and shared after; art that moves is made for the asking and stored nowhere.
    package func faceArt(triangles: [SIMD2<Float>], z: Double, keep: Bool) -> SurfaceMesh {
        guard keep else {
            let mesh = ExtrusionSpec.faceArt(triangles: triangles, z: z)
            lock.lock()
            count += 1
            lock.unlock()
            return mesh
        }
        let key = FaceKey(digest: TriangleDigest(triangles), z: z)
        lock.lock()
        tick += 1
        if let kept = faces[key] {
            faces[key]!.used = tick
            lock.unlock()
            return kept.mesh
        }
        lock.unlock()
        let mesh = ExtrusionSpec.faceArt(triangles: triangles, z: z)
        let size = Self.bytes(of: mesh) + MemoryLayout<FaceKey>.stride
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = faces[key] { return kept.mesh }
        guard size <= cap else { return mesh }
        tick += 1
        faces[key] = Art(mesh: mesh, size: size, used: tick)
        artHeld += size
        trim()
        return mesh
    }

    /// Flat art laid on `surface` about the chart place `place` (`SurfaceArt.lift(triangles:chart:…)`). Art at rest on
    /// a surface at rest is asked with `keep`: made the first time and shared after, by the surface it lies on, which
    /// the cache hands out as one surface while it keeps it; art that moves, or lies on a surface that moves, is
    /// lifted for the asking and stored nowhere. Nil where the surface has no chart.
    package func chartArt(triangles: [SIMD2<Float>], on surface: SurfaceMesh, at place: SIMD2<Double>, tolerance: Double, keep: Bool) -> SurfaceMesh? {
        guard let locator = surface.chartLocator else { return nil }
        guard keep else {
            let mesh = SurfaceArt.lift(triangles: triangles, chart: locator, at: place, tolerance: tolerance)
            lock.lock()
            count += 1
            lock.unlock()
            return mesh
        }
        let key = ChartArtKey(surface: surface.id, x: place.x, y: place.y, digest: TriangleDigest(triangles), tolerance: tolerance)
        lock.lock()
        tick += 1
        if let kept = chartArts[key] {
            chartArts[key]!.used = tick
            lock.unlock()
            return kept.mesh
        }
        lock.unlock()
        let mesh = SurfaceArt.lift(triangles: triangles, chart: locator, at: place, tolerance: tolerance)
        let size = Self.bytes(of: mesh) + MemoryLayout<ChartArtKey>.stride
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = chartArts[key] { return kept.mesh }
        guard size <= cap else { return mesh }
        tick += 1
        chartArts[key] = Art(mesh: mesh, size: size, used: tick)
        artHeld += size
        trim()
        return mesh
    }

    /// The slab of a spec, cut the first time the spec is asked for and shared after: every use whose path and
    /// thickness are equal draws one mesh. Its bytes count with the lofts'.
    package func mesh(for spec: ExtrusionSpec) throws -> SurfaceMesh {
        lock.lock()
        tick += 1
        if let kept = slabs[spec] {
            slabs[spec]!.used = tick
            lock.unlock()
            return kept.mesh
        }
        lock.unlock()
        let mesh = try spec.mesh()
        let size = Self.bytes(of: mesh) + 2 * Self.bytes(of: spec)
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = slabs[spec] { return kept.mesh }
        guard size <= cap else { return mesh }
        tick += 1
        slabs[spec] = (mesh, size, tick)
        loftHeld += size
        trim()
        return mesh
    }

    /// The shell of a spec on a loft, made the first time the pair is asked for and shared after. Its bytes count
    /// with the lofts'.
    package func shell(for spec: ShellSpec, on loft: Loft) throws -> Shell {
        let key = ShellKey(host: loft.spec, shell: spec)
        lock.lock()
        tick += 1
        if let kept = shells[key] {
            shells[key]!.used = tick
            lock.unlock()
            return kept.shell
        }
        lock.unlock()
        let shell = try Shell(spec, on: loft)
        let size = Self.bytes(of: shell.mesh) + 2 * (shell.heldBytes + Self.bytes(of: loft.spec))
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = shells[key] { return kept.shell }
        guard size <= cap else { return shell }
        tick += 1
        shells[key] = (shell, size, tick)
        loftHeld += size
        trim()
        return shell
    }

    /// A wrap's rings, worked out from `sources` the first time its key is asked for and shared after, a second
    /// thread asking for a key being worked out waiting for the first's. A wrap that is refused is kept nowhere.
    package func wrap(for key: WrapKey, sources: () -> [WrapSource]) throws -> Wrap.Result {
        flight.lock()
        while makingWraps.contains(key) { flight.wait() }
        lock.lock()
        tick += 1
        if let kept = wraps[key] {
            wraps[key]!.used = tick
            lock.unlock()
            flight.unlock()
            return kept.result
        }
        lock.unlock()
        makingWraps.insert(key)
        flight.unlock()
        defer {
            flight.lock()
            makingWraps.remove(key)
            flight.broadcast()
            flight.unlock()
        }
        let result = try Wrap.rings(axis: key.axis, front: key.front, stations: key.stations, around: key.around,
                                    bridge: key.bridge, sources: sources())
        let radii = result.stations.reduce(0) { total, station in
            if case let .radii(r) = station.ring { return total + r.count }
            return total
        }
        let size = radii * MemoryLayout<Double>.stride + result.stations.count * MemoryLayout<LoftSpec.Station>.stride
            + MemoryLayout<WrapKey>.stride + key.sources.count * MemoryLayout<WrapKey.Source>.stride
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = wraps[key] { return kept.result }
        guard size <= cap else { return result }
        tick += 1
        wraps[key] = (result, size, tick)
        loftHeld += size
        trim()
        return result
    }

    /// A surface's open shares, cast against `sources` the first time its key is asked for and shared after, a second
    /// thread asking for a key being cast waiting for the first's.
    package func open(for key: OcclusionKey, surface: SurfaceMesh, sources: () -> [WrapSource]) -> [Float] {
        flight.lock()
        while makingOpens.contains(key) { flight.wait() }
        lock.lock()
        tick += 1
        if let kept = opens[key] {
            opens[key]!.used = tick
            lock.unlock()
            flight.unlock()
            return kept.shares
        }
        lock.unlock()
        makingOpens.insert(key)
        flight.unlock()
        defer {
            flight.lock()
            makingOpens.remove(key)
            flight.broadcast()
            flight.unlock()
        }
        let disk = DiskCache.shared
        let name = disk.map { _ in key.diskName }
        let shares: [Float]
        if let disk, let name, let kept = Self.shares(disk.read(kind: Self.opensKind, name: name), count: surface.positions.count) {
            shares = kept
        } else {
            shares = Occlusion.open(surface, against: sources(), own: key.own, reach: key.reach, rays: key.rays,
                                    albedos: key.albedos.isEmpty ? nil : key.albedos)
            if let disk, let name { disk.write(kind: Self.opensKind, name: name, payload: shares.withUnsafeBytes { Data($0) }) }
        }
        let size = shares.count * MemoryLayout<Float>.stride + MemoryLayout<OcclusionKey>.stride
            + key.sources.count * MemoryLayout<SurfaceDigest>.stride
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = opens[key] { return kept.shares }
        guard size <= cap else { return shares }
        tick += 1
        opens[key] = (shares, size, tick)
        loftHeld += size
        trim()
        return shares
    }

    /// The kind a surface's open shares are kept under in the disk cache.
    static let opensKind = "occlusion"

    /// The shares a disk entry holds, nil where it holds none or not one a vertex.
    static func shares(_ payload: Data?, count: Int) -> [Float]? {
        guard let payload, payload.count == count * MemoryLayout<Float>.stride else { return nil }
        return payload.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
    }

    /// Forgets every open share this cache holds, so the next ask casts or reads the disk again; for a test.
    package func forgetOpens() {
        lock.lock()
        defer { lock.unlock() }
        for (_, kept) in opens { loftHeld -= kept.size }
        opens.removeAll()
    }

    /// `art` with its host's open shares as `make` gives it, made once for each art and host.
    package func carriedOpen(art: SurfaceMesh, host: SurfaceMesh, _ make: () -> SurfaceMesh) -> SurfaceMesh {
        let key = CarriedOpenKey(art: art.id, host: host.id)
        lock.lock()
        if let kept = carriedOpens[key] {
            lock.unlock()
            return kept
        }
        lock.unlock()
        let made = make()
        lock.lock()
        defer { lock.unlock() }
        if let kept = carriedOpens[key] { return kept }
        if carriedOpens.count >= Self.carriedOpensMost { carriedOpens = [:] }
        carriedOpens[key] = made
        return made
    }

    /// A caster over `host`'s triangles, bare, for the nearest point of it; made once a host.
    package func hostRays(_ host: SurfaceMesh) -> MeshRays {
        lock.lock()
        if let kept = hostCasters[host.id] {
            lock.unlock()
            return kept
        }
        lock.unlock()
        let p = host.positions, ix = host.indices
        var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
        triangles.reserveCapacity(ix.count / 3)
        for k in stride(from: 0, to: ix.count - 2, by: 3) {
            triangles.append((Occlusion.d(p[Int(ix[k])]), Occlusion.d(p[Int(ix[k + 1])]), Occlusion.d(p[Int(ix[k + 2])])))
        }
        let made = MeshRays(triangles: triangles)
        lock.lock()
        defer { lock.unlock() }
        if let kept = hostCasters[host.id] { return kept }
        if hostCasters.count >= Self.hostCastersMost { hostCasters = [:] }
        hostCasters[host.id] = made
        return made
    }

    /// A landing's points, worked out from `sources` the first time its key is asked for and shared after, a second
    /// thread asking for a key being worked out waiting for the first's. A landing that is refused is kept nowhere.
    package func landing(for key: LandingKey, sources: () -> [WrapSource]) throws -> [SIMD3<Double>] {
        flight.lock()
        while makingLandings.contains(key) { flight.wait() }
        lock.lock()
        tick += 1
        if let kept = landings[key] {
            landings[key]!.used = tick
            lock.unlock()
            flight.unlock()
            return kept.points
        }
        lock.unlock()
        makingLandings.insert(key)
        flight.unlock()
        defer {
            flight.lock()
            makingLandings.remove(key)
            flight.broadcast()
            flight.unlock()
        }
        let points = try Landing.landed(key.points, on: sources())
        // The key holds the points as given, and the entry the points as landed.
        let size = 2 * points.count * MemoryLayout<SIMD3<Double>>.stride
            + MemoryLayout<LandingKey>.stride + key.sources.count * MemoryLayout<WrapKey.Source>.stride
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = landings[key] { return kept.points }
        guard size <= cap else { return points }
        tick += 1
        landings[key] = (points, size, tick)
        loftHeld += size
        trim()
        return points
    }

    /// A sheet's cast, worked out from `sources` the first time its key is asked for and shared after, a second
    /// thread asking for a key being worked out waiting for the first's. A cast that is refused is kept nowhere.
    package func sheetCast(for key: SheetCastKey, sources: () -> [WrapSource]) throws -> SheetCast.Result {
        flight.lock()
        while makingSheetCasts.contains(key) { flight.wait() }
        lock.lock()
        tick += 1
        if let kept = sheetCasts[key] {
            sheetCasts[key]!.used = tick
            lock.unlock()
            flight.unlock()
            return kept.result
        }
        lock.unlock()
        makingSheetCasts.insert(key)
        flight.unlock()
        defer {
            flight.lock()
            makingSheetCasts.remove(key)
            flight.broadcast()
            flight.unlock()
        }
        let result = try SheetCast.cast(rows: key.rows, around: key.around, points: key.points, measures: key.measures, onto: sources())
        // The key holds the grid as written, and the entry the grid as cast.
        let size = key.size + result.size
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = sheetCasts[key] { return kept.result }
        guard size <= cap else { return result }
        tick += 1
        sheetCasts[key] = (result, size, tick)
        loftHeld += size
        trim()
        return result
    }

    /// A cage's arrangement subdivided to `levels` and laid out as a surface, made the first time the arrangement,
    /// its creases and the level are asked for and shared after, so a cage whose points move is placed again by the
    /// kept map's sums alone. A cage with a chart is laid out with it, its own surface beside the same cage's uncharted.
    package func cageSurface(for arrangement: Cage.Arrangement, levels: Int, chart: CageChart? = nil) -> CageSurface {
        let key = CageKey(arrangement: arrangement, levels: levels, chart: chart)
        lock.lock()
        tick += 1
        if let kept = cageSurfaces[key] {
            cageSurfaces[key]!.used = tick
            lock.unlock()
            return kept.surface
        }
        lock.unlock()
        let surface = CageSurface(subdividing: arrangement, levels: levels, chart: chart)
        // The key holds the arrangement as written, the surface the level's.
        let written = arrangement.faces.reduce(0) { $0 + $1.count } * MemoryLayout<Int>.stride * 4
        let size = surface.heldBytes + written + MemoryLayout<CageKey>.stride
        lock.lock()
        defer { lock.unlock() }
        cageSurfacesLaid += 1
        if let kept = cageSurfaces[key] { return kept.surface }
        guard size <= cap else { return surface }
        tick += 1
        cageSurfaces[key] = (surface, size, tick)
        loftHeld += size
        trim()
        return surface
    }

    /// A cage's mesh at `levels`, with each control point's `shares` where given and its normals blended toward the
    /// surfaces `joining` names where given: made the first time its surface, points, shares and joins are asked for
    /// and shared after, its surface from `cageSurface(for:levels:)` and its pull from `cagePull(for:levels:joining:)`.
    package func mesh(for cage: Cage, levels: Int, shares: [CarriedShare]? = nil, joining: CageJoining? = nil,
                      chart: CageChart? = nil) -> SurfaceMesh {
        let key = CageMeshKey(cage: CageKey(arrangement: cage.arrangement, levels: levels, chart: chart),
                              points: SurfaceDigest(positions: cage.points.map(\.vector), indices: []),
                              shares: shares.map(Self.digest(of:)), joining: joining.flatMap { $0.joins.isEmpty ? nil : $0 })
        lock.lock()
        tick += 1
        if let kept = cageMeshes[key] {
            cageMeshes[key]!.used = tick
            lock.unlock()
            return kept.mesh
        }
        lock.unlock()
        var mesh = cageSurface(for: cage.arrangement, levels: levels, chart: chart).mesh(for: cage.points, shares: shares)
        if let joining = key.joining {
            mesh = cagePull(for: cage.arrangement, levels: levels, joining: joining, chart: chart).applied(to: mesh)
        }
        let size = Self.bytes(of: mesh) + MemoryLayout<CageMeshKey>.stride
        lock.lock()
        defer { lock.unlock() }
        count += 1
        if let kept = cageMeshes[key] { return kept.mesh }
        guard size <= cap else { return mesh }
        tick += 1
        cageMeshes[key] = (mesh, size, tick)
        loftHeld += size
        trim()
        return mesh
    }

    /// How a cage's mesh at `levels` is pulled toward the surfaces `joining` names, worked once from the cage as it
    /// rests in `joining` and shared by every frame of that cage at that level, whatever its points do. A cage with a
    /// chart has a vertex a side of each seam, so its pull is worked over the surface laid out with the chart.
    package func cagePull(for arrangement: Cage.Arrangement, levels: Int, joining: CageJoining, chart: CageChart? = nil) -> CagePull {
        let key = CagePullKey(cage: CageKey(arrangement: arrangement, levels: levels, chart: chart), joining: joining)
        lock.lock()
        tick += 1
        if let kept = cagePulls[key] {
            cagePulls[key]!.used = tick
            lock.unlock()
            return kept.pull
        }
        lock.unlock()
        let resting = cageSurface(for: arrangement, levels: levels, chart: chart).mesh(for: joining.rest)
        let pull = CagePull(resting: resting, joins: joining.joins)
        let size = pull.pulls.count * MemoryLayout<SIMD3<Double>>.stride + MemoryLayout<CagePullKey>.stride
        lock.lock()
        defer { lock.unlock() }
        if let kept = cagePulls[key] { return kept.pull }
        guard size <= cap else { return pull }
        tick += 1
        cagePulls[key] = (pull, size, tick)
        loftHeld += size
        trim()
        return pull
    }

    /// How many cage morphs this cache has baked since it was.
    package var morphsMade: Int {
        lock.lock()
        defer { lock.unlock() }
        return morphsLaid
    }

    /// A cage's shapes baked at `levels`, `make` called the first time its key and level are asked for and the morph
    /// kept after, its rest mesh's bytes and its shapes' counted against the cap.
    package func morph(for key: MorphKey, levels: Int, make: () -> SurfaceMorph) -> SurfaceMorph {
        let leveled = LeveledMorphKey(key: key, levels: levels)
        lock.lock()
        tick += 1
        if let kept = morphs[leveled] {
            morphs[leveled]!.used = tick
            lock.unlock()
            return kept.morph
        }
        lock.unlock()
        let morph = make()
        let size = Self.bytes(of: morph.base) + morph.heldBytes + MemoryLayout<LeveledMorphKey>.stride
        lock.lock()
        defer { lock.unlock() }
        morphsLaid += 1
        if let kept = morphs[leveled] { return kept.morph }
        guard size <= cap else { return morph }
        tick += 1
        morphs[leveled] = (morph, size, tick)
        loftHeld += size
        trim()
        return morph
    }

    /// A digest of control points' shares, each its four shares and its four carriers' indices.
    fileprivate static func digest(of shares: [CarriedShare]) -> SurfaceDigest {
        var words: [SIMD3<Double>] = []
        words.reserveCapacity(2 * shares.count)
        for s in shares {
            let index = UInt32(s.index[0]) | UInt32(s.index[1]) << 8 | UInt32(s.index[2]) << 16 | UInt32(s.index[3]) << 24
            words.append(SIMD3(Double(s.share[0]), Double(s.share[1]), Double(s.share[2])))
            words.append(SIMD3(Double(s.share[3]), Double(index), 0))
        }
        return SurfaceDigest(positions: words, indices: [])
    }

    /// Past the cap, the least recently used of every kind go until the cache is an eighth under it; the one just
    /// stored, the most recent, goes last. Called with the lock held.
    private func trim() {
        guard loftHeld + artHeld > cap else { return }
        let floor = cap - cap / 8
        enum Key { case loft(LoftSpec), art(ArtKey), slab(ExtrusionSpec), face(FaceKey), shell(ShellKey), wrap(WrapKey), landing(LandingKey), sheet(SheetCastKey), cage(CageKey), cageMesh(CageMeshKey), cagePull(CagePullKey), morph(LeveledMorphKey), open(OcclusionKey), chartArt(ChartArtKey) }
        var all: [(used: UInt64, key: Key)] = entries.map { ($0.value.used, .loft($0.key)) } + arts.map { ($0.value.used, .art($0.key)) }
            + slabs.map { ($0.value.used, .slab($0.key)) } + faces.map { ($0.value.used, .face($0.key)) } + shells.map { ($0.value.used, .shell($0.key)) }
            + wraps.map { ($0.value.used, .wrap($0.key)) } + landings.map { ($0.value.used, .landing($0.key)) } + sheetCasts.map { ($0.value.used, .sheet($0.key)) }
            + cageSurfaces.map { ($0.value.used, .cage($0.key)) } + cageMeshes.map { ($0.value.used, .cageMesh($0.key)) } + opens.map { ($0.value.used, .open($0.key)) }
            + cagePulls.map { ($0.value.used, .cagePull($0.key)) } + morphs.map { ($0.value.used, .morph($0.key)) } + chartArts.map { ($0.value.used, .chartArt($0.key)) }
        all.sort { $0.used < $1.used }
        for old in all {
            guard loftHeld + artHeld > floor else { break }
            switch old.key {
            case .loft(let spec): if let gone = entries.removeValue(forKey: spec) { loftHeld -= gone.size }
            case .art(let key): if let gone = arts.removeValue(forKey: key) { artHeld -= gone.size }
            case .slab(let spec): if let gone = slabs.removeValue(forKey: spec) { loftHeld -= gone.size }
            case .face(let key): if let gone = faces.removeValue(forKey: key) { artHeld -= gone.size }
            case .shell(let key): if let gone = shells.removeValue(forKey: key) { loftHeld -= gone.size }
            case .wrap(let key): if let gone = wraps.removeValue(forKey: key) { loftHeld -= gone.size }
            case .landing(let key): if let gone = landings.removeValue(forKey: key) { loftHeld -= gone.size }
            case .sheet(let key): if let gone = sheetCasts.removeValue(forKey: key) { loftHeld -= gone.size }
            case .cage(let key): if let gone = cageSurfaces.removeValue(forKey: key) { loftHeld -= gone.size }
            case .cageMesh(let key): if let gone = cageMeshes.removeValue(forKey: key) { loftHeld -= gone.size }
            case .cagePull(let key): if let gone = cagePulls.removeValue(forKey: key) { loftHeld -= gone.size }
            case .morph(let key): if let gone = morphs.removeValue(forKey: key) { loftHeld -= gone.size }
            case .open(let key): if let gone = opens.removeValue(forKey: key) { loftHeld -= gone.size }
            case .chartArt(let key): if let gone = chartArts.removeValue(forKey: key) { artHeld -= gone.size }
            }
        }
    }
}

/// A digest of a list of art triangles: their count and two independent 64-bit hashes of their bytes, so a key that
/// stands for thousands of points costs a few words and two lists that differ share a digest with no reasonable odds.
struct TriangleDigest: Hashable {
    let count: Int
    let a: UInt64, b: UInt64

    init(_ triangles: [SIMD2<Float>]) {
        count = triangles.count
        // FNV-1a over each coordinate's bits, and a multiply-xorshift mix of the same words from another seed.
        var a: UInt64 = 0xcbf2_9ce4_8422_2325, b: UInt64 = 0x9e37_79b9_7f4a_7c15
        for p in triangles {
            let bits = UInt64(p.x.bitPattern) | UInt64(p.y.bitPattern) << 32
            a = (a ^ (bits & 0xffff_ffff)) &* 0x0000_0100_0000_01b3
            a = (a ^ (bits >> 32)) &* 0x0000_0100_0000_01b3
            b = (b ^ bits) &* 0xbf58_476d_1ce4_e5b9
            b ^= b >> 31
        }
        self.a = a
        self.b = b
    }
}
