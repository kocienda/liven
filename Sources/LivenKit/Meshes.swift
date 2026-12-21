import Foundation
import CoreGraphics
import LivenEngine
import simd

/// A mesh: a surface in a part of a member in depth, lofted from rings along an axis (`Loft`) or extruded from a
/// flat path `d` by `thick` (`ExtrusionSpec`), a slab standing in its part at `at` with its front face toward
/// `side`. It is drawn at its true place in the world with its depth written as it paints, in tones stepped by the
/// light: two by default, up to twelve with `tones`, blended with `smooth`, with a cap of `shine` where it most faces
/// the light, and a loft with a `[pattern]` laid by its address in its own tones. It is made once when the movie is
/// read, and every use whose numbers are the same shares the one surface.
struct MeshShape: Form {
    let paint: Paint
    let tones: FormTones
    /// The share of a sphere's width the light falls on: the facing past which a fragment is in color.
    let lit: Double
    /// How many tones the light steps it in, 2 to 12, and whether they blend into one another.
    let toneCount: Int
    let smooth: Bool
    /// The width of its cap of shine, 0 for none to 1 for the whole side facing the light.
    let shine: Double
    /// Its tones past its shade, near and far; its shine's color, near and far; and its pattern, near and far.
    let deeper: [Fill], farDeeper: [Fill]?
    let shineFill: Fill?, farShineFill: Fill?
    let pattern: Pattern?, farPattern: Pattern?
    /// The surface as its rings and axis are written: in its part's space, or for a lock in its root's frame, where
    /// the scene lofts it again once its host is lofted (`Scene.rootedMeshes`). Nil for a slab.
    let loft: Loft?
    let mesh: SurfaceMesh
    /// A slab's thickness, and the transform that stands its surface in its part: its front face toward its `side`,
    /// its path's origin at its `at`. Nil for a loft, whose surface is in its part's space already.
    let thick: Double?
    let place: Transform3?
    /// For a lock: the `id` of the mesh of its part it grows from, and the address on it it grows from.
    /// For a shell: the `id` of the mesh it lies on, and the address its region is written about.
    let over: String?
    let address: SurfaceAddress?
    /// For a shell, what it writes of its surface: its region, its rise, its edge and its swells. The scene makes
    /// its surface on its host once the host is lofted (`Scene.rootedMeshes`); its `loft` is nil and its `mesh` empty.
    let shell: ShellKeys?
    /// For a mesh whose axis names parts: its axis as written and its rings, lofted by the scene through the named
    /// joints as its member's skeleton rests (`Scene.bentMeshes`), and bent by its parts' turns in each frame. Its
    /// `loft` is nil and its `mesh` empty until then.
    let bend: Bend?
    /// How far it gives where it rests on its use's floor, in the floor's px: 0 for a mesh that is rigid. A lock is
    /// pressed by the mesh it grows from.
    let press: Double
    /// Whether it writes `press`, 0 included: a written 0 keeps it rigid whatever its material gives.
    let pressWritten: Bool
    /// The color its back faces are painted, seen through a hole an open relief leaves in it; nil for its front's.
    private(set) var inside: CGColor? = nil
    /// The depth, px, a relief sunk in it stands under its ringed surface for each tone deeper it is painted
    /// (`hollow`); 0 tones no hollow.
    private(set) var hollow = 0.0
    /// The `id` of a mesh of its part this one crosses and is shaded into there, over `meld` px.
    private(set) var into: String? = nil
    /// How tall it stands on its floor at rest, in its own px, the measure its material's `give` is a share of: a
    /// loft's widest ring across, a slab's path's height (`Scene.restingPress`).
    let girth: Double
    /// For a lock grown from a mesh lofted from rings: px from its foot over which its painted normals are blended
    /// toward its host's, so its tone steps across the join as the host's does. 0 for none.
    let meld: Double
    /// For a mesh that wraps others: its sources, bridge and stations, and the spec it is lofted by once the scene
    /// has worked its rings out from its sources (`Scene.rootedMeshes`). Its `loft` is nil and its `mesh` empty until
    /// then, and its `girth` 0.
    private(set) var wrap: Wrapping? = nil
    /// For a mesh written as a surface of rings in space: the spec it is lofted by, and whether it lands a ring on
    /// other meshes, in which case its `loft` is nil and its `mesh` empty until the scene has made those.
    private(set) var free: FreeSurface? = nil
    /// Its lit finish (`finish = "lit"`); nil for the stepped tones every mesh is painted in unless it says.
    private(set) var finish: Finish? = nil
    /// For a mesh written as a cage: its points and the faces between them, smoothed by the scene to the size it is
    /// drawn at. Its `loft` is nil and its `mesh` empty until then.
    private(set) var cage: Caged? = nil
    /// The line the painter draws where it ends in front of another surface or crosses one (`edge_line`); nil for
    /// none.
    private(set) var edgeLine: EdgeLineKeys? = nil
    /// How many steps down its ramp every sample of it starts (`tone`), 0 for where its facing puts it.
    private(set) var toneStart = 0
    /// How many steps deeper it is painted where another surface shades it from the light (`shaded`), 0 for none.
    private(set) var shaded = 0

    /// An axis through parts: each point a part's joint or three numbers in the mesh's part's space, the spec its rings
    /// make with the names standing at the origin until the skeleton places them, and how much of each stretch beside
    /// a joint its turn is spread over (`blend`).
    struct Bend {
        let axis: [FormPoint]
        let spec: LoftSpec
        let blend: Double
    }

    init(_ t: Table, _ env: Env) throws {
        // A wrap's refusals come first, so a key it does not take is named as the wrap's before any other reading
        // of the mesh trips on it; `Scene.checkMesh` holds them too.
        // A cage's come before both, since it takes none of their keys.
        try Self.checkCage(t)
        try Self.checkFree(t)
        try Self.checkWrap(t)
        finish = try Finish(t, env)
        edgeLine = try Self.readEdgeLine(t, env)
        toneStart = try Self.readToneStart(t)
        shaded = try Self.readShaded(t)
        if Self.writesShell(t) {
            let read = try Self.readShell(t)
            shell = read.keys
            over = read.over
            address = read.address
            loft = nil
            mesh = SurfaceMesh(positions: [], normals: [], indices: [])
            thick = nil
            place = nil
            bend = nil
            press = 0
            pressWritten = false
            girth = 0
            meld = 0
            pattern = nil
            farPattern = nil
            // Its `edge` is how it comes down to its host, no paint key.
            var values = t.values
            values["edge"] = nil
            (paint, tones, lit, toneCount, smooth, shine, deeper, farDeeper, shineFill, farShineFill) = try Self.painting(Table(values, path: t.path, written: t.written), env)
            return
        }
        shell = nil
        // A cage: its points and faces, smoothed by the scene once its part's place and drawn size are known.
        if Self.writesCage(t) {
            var read = try Self.readCage(t)
            (meld, read.into) = try Self.cageMelding(t)
            cage = read
            loft = nil
            mesh = SurfaceMesh(positions: [], normals: [], indices: [])
            thick = nil
            place = nil
            over = nil
            address = nil
            bend = nil
            (paint, tones, lit, toneCount, smooth, shine, deeper, farDeeper, shineFill, farShineFill) = try Self.painting(t, env)
            press = try Self.pressing(t)
            pressWritten = t.has("press")
            girth = Self.cageGirth(read.cage)
            pattern = nil
            farPattern = nil
            inside = try Self.insideColor(t, env)
            return
        }
        if t.has("d") {
            if t.has("soften") {
                throw LivenError("\(t.here("soften")): `soften` smooths the tones of a mesh lofted on a grid; a `mesh` extruded from a path `d` is a slab, its edges creased by design, and takes none")
            }
            for key in ["rings", "axis", "around", "steps", "over", "address", "pattern", "blend", "cut", "cut_at", "cut_and", "cut_and_at", "rim", "hollow"] where t.has(key)
                && !(key == "pattern" && MeshShape.writesMaterialPattern(t)) {
                throw LivenError(key == "rings" || key == "axis"
                    ? "\(t.here(key)): a `mesh` is lofted from `rings` along an `axis` or extruded from a path `d` by `thick`, not both"
                    : "\(t.here(key)): a `mesh` extruded from a path `d` takes no `\(key)`" + (key == "pattern" ? "; lay marks on its faces instead" : ""))
            }
            let data: PathData
            do { data = try PathData(parsing: try t.require("d", try t.string("d"))) } catch let e as PathData.ParseError {
                throw LivenError("\(t.here("d")): \(e)")
            }
            guard let thick = try t.number("thick") else {
                throw LivenError("`\(t.path)` is extruded from `d`: give it `thick`, its whole thickness in px, half each way from the path's plane")
            }
            guard thick > 0, thick.isFinite else { throw LivenError("\(t.here("thick")) is the slab's whole thickness in px, more than 0") }
            let at = try t.numbers("at", count: [3]) ?? [0, 0, 0]
            guard at.allSatisfy(\.isFinite) else { throw LivenError("\(t.here("at")) is where the path's origin stands in its part, `[x, y, z]`") }
            let sideWord = try t.string("side") ?? "front"
            guard let side = Scene.markSides[sideWord] else {
                throw LivenError("\(t.here("side")) is the way the slab's front face looks, front, back, left, right, top or bottom, not `\(sideWord)`")
            }
            let evenOdd: Bool
            switch try t.string("rule") ?? "nonzero" {
            case "nonzero": evenOdd = false
            case "evenodd": evenOdd = true
            case let other: throw LivenError("\(t.here("rule")) is nonzero or evenodd, not `\(other)`")
            }
            let spec = ExtrusionSpec(path: data.cgPath(.identity), evenOdd: evenOdd, thick: thick)
            do {
                mesh = try SurfaceCache.shared.mesh(for: spec)
            } catch {
                throw LivenError("\(t.here("d")): \(error)")
            }
            loft = nil
            self.thick = thick
            place = Transform3(turn: Turn3(from: .near, to: side), move: Direction3(at[0], at[1], at[2]))
            over = nil
            address = nil
            bend = nil
            (paint, tones, lit, toneCount, smooth, shine, deeper, farDeeper, shineFill, farShineFill) = try Self.painting(t, env)
            press = try Self.pressing(t)
            pressWritten = t.has("press")
            girth = Double(data.cgPath(.identity).boundingBoxOfPath.height)
            meld = 0
            pattern = nil
            farPattern = nil
            return
        }
        for key in ["thick", "rule"] where t.has(key) {
            throw LivenError("\(t.here(key)): `\(key)` stands a `mesh` extruded from a path `d`; one lofted from `rings` takes none")
        }
        // A surface of rings in space: its rings stand where its function gave them, with no axis.
        if t.has("surface") {
            let read = try Self.readFree(t)
            over = nil
            address = nil
            thick = nil
            place = nil
            bend = nil
            (meld, into) = try Self.melding(t, grown: false, bends: false)
            (paint, tones, lit, toneCount, smooth, shine, deeper, farDeeper, shineFill, farShineFill) = try Self.painting(t, env)
            press = try Self.pressing(t)
            pressWritten = t.has("press")
            girth = read.girth
            (pattern, farPattern) = try Self.patterning(t, env, hasFar: tones.far != nil)
            inside = try Self.insideColor(t, env)
            hollow = read.spec.hollow
            free = FreeSurface(spec: read.spec, landings: try Self.readLand(t))
            free?.cast = try Self.readCast(t, rows: read.spec.free?.rows ?? 0, around: read.spec.free?.around ?? 0)
            // One that lands a ring or is cast is made by the scene once the meshes it names are.
            if t.has("land") || t.has("cast") {
                loft = nil
                mesh = SurfaceMesh(positions: [], normals: [], indices: [])
                return
            }
            do {
                let (lofted, surface) = try SurfaceCache.shared.mesh(for: read.spec)
                loft = lofted
                mesh = surface
            } catch {
                throw LivenError("\(t.here("surface")): \(error)")
            }
            return
        }
        guard let raw = t.values["axis"] as? [Any] else {
            throw LivenError(t.has("axis") ? "\(t.here("axis")) is two or more points, each three numbers `[x, y, z]` or a part's name" : "`\(t.path)` needs `axis`, two or more points of three numbers, `[[x, y, z], …]`, in its part's space, or parts' names")
        }
        let points = try raw.enumerated().map { k, v -> FormPoint in
            if let name = v as? String { return .joint(name) }
            guard let p = v as? [Any], p.count == 3, let n = p.map({ Table.double($0) }) as? [Double], n.allSatisfy(\.isFinite) else {
                throw LivenError("`\(t.path).axis[\(k)]` is a point of three numbers, `[x, y, z]`, or a part's name, its joint")
            }
            return .at(Point3(n[0], n[1], n[2]))
        }
        let named = points.indices.filter { if case .joint = points[$0] { true } else { false } }
        if let first = named.first, let last = named.last {
            // Numbers stand before the first name and after the last, never between two.
            if let k = (first ... last).first(where: { if case .at = points[$0] { true } else { false } }) {
                throw LivenError("`\(t.path).axis[\(k)]`: an axis through parts runs from joint to joint, and three numbers stand only before the first part's name or after the last")
            }
            if named.count > SurfaceBones.most {
                throw LivenError("\(t.here("axis")) names \(named.count) parts, and a mesh bends through at most \(SurfaceBones.most): a longer one is two meshes that meet at a shared joint")
            }
        }
        if named.isEmpty, t.has("blend") {
            throw LivenError("\(t.here("blend")): `blend` spreads the turn of a mesh bent through parts at each joint, and this axis names no part")
        }
        let axis = points.map { if case .at(let p) = $0 { p } else { Point3.origin } }
        // A wrap takes its rings from the meshes it wraps, worked out by the scene once they are lofted.
        let wrapped = t.has("wrap") ? try Wrapping.read(t) : nil
        let ringList: [Any]
        if wrapped != nil {
            ringList = []
        } else if let list = t.values["rings"] as? [Any] {
            ringList = list
        } else {
            throw LivenError(t.has("rings") ? "\(t.here("rings")) is a list of rings, each `{ at, size }` or `{ at, radii }`" : "`\(t.path)` needs `rings`, a list of rings, each `{ at, size }` or `{ at, radii }`")
        }
        let stations = wrapped != nil ? Wrapping.placeholder : try ringList.enumerated().map { k, v -> LoftSpec.Station in
            guard let values = v as? [String: Any] else { throw LivenError("`\(t.path).rings[\(k)]` is a ring, `{ at, size }` or `{ at, radii }`") }
            let r = Table(values, path: "\(t.path).rings[\(k)]")
            try r.only(["at", "size", "radii", "shift"])
            let at = try r.require("at", try r.number("at"))
            let shift = try r.numbers("shift", count: [2]) ?? [0, 0]
            let ring: LoftSpec.Ring
            switch (r.has("size"), r.has("radii")) {
            case (true, false):
                let size = try r.numbers("size", count: [2])!
                ring = .ellipse(w: size[0], d: size[1])
            case (false, true):
                guard let list = r.values["radii"] as? [Any], let radii = list.map({ Table.double($0) }) as? [Double] else {
                    throw LivenError("\(r.here("radii")) is three or more distances from the axis, the first at the front")
                }
                ring = .radii(radii)
            case (true, true): throw LivenError("`\(r.path)` is an ellipse by `size` or a ring of `radii`, not both")
            case (false, false): throw LivenError("`\(r.path)` needs `size = [w, d]` or `radii = [r0, r1, …]`")
            }
            return LoftSpec.Station(at: at, ring: ring, shift: SIMD2(shift[0], shift[1]))
        }
        func whole(_ key: String, _ fallback: Int) throws -> Int {
            guard let d = try t.number(key) else { return fallback }
            guard d == d.rounded(), abs(d) < 1e6 else { throw LivenError("\(t.here(key)) is a whole number") }
            return Int(d)
        }
        let around = try whole("around", wrapped == nil ? 32 : Wrapping.defaultAround), steps = try whole("steps", wrapped == nil ? 8 : Wrapping.defaultSteps)
        if wrapped != nil, !Wrapping.aroundRange.contains(around) {
            throw LivenError("\(t.here("around")) is how many rays a wrap casts round each ring, a whole number from \(Wrapping.aroundRange.lowerBound) to \(Wrapping.aroundRange.upperBound)")
        }
        // A lock: grown from an address on another mesh of its part, its axis written in the root's frame from there.
        over = try t.string("over")
        switch (over, t.has("address")) {
        case (nil, true):
            throw LivenError("\(t.here("address")): an `address` places a mesh grown from another, which `over` names")
        case (_?, false):
            throw LivenError("`\(t.path)` grows from the mesh `over` names: give it `address = [along, around]`, the share of the host's axis from 0 to 1 and degrees from its front")
        case (_?, true):
            // Over a cage the address is a place on its chart or a point's name, which `meshRoots` reads once it knows
            // the host is a cage: an address no loft reads is kept unread here and refused there for a loft.
            if t.values["address"] is String {
                address = nil
            } else {
                guard let a = try? t.numbers("address", count: [2]), a.allSatisfy(\.isFinite) else {
                    throw LivenError("\(t.here("address")) is `[along, around]`: the share of the host's axis from 0 to 1, and degrees from its front; over a cage, a place on its chart `[x, y]` in px or one of its points by name")
                }
                let turned = a[1].truncatingRemainder(dividingBy: 360)
                address = (0...1).contains(a[0]) ? SurfaceAddress(a[0], turned < 0 ? turned + 360 : turned) : nil
            }
            if axis[0] != Point3(0, 0, 0) {
                throw LivenError("`\(t.path).axis[0]`: a mesh grown from another starts at its address, so its axis is written in the root's frame from `[0, 0, 0]`")
            }
        case (nil, false):
            address = nil
        }
        if !named.isEmpty, over != nil {
            throw LivenError("\(t.here("axis")): a mesh grown from another rides its host whole, so its axis names no part")
        }
        (meld, into) = try Self.melding(t, grown: over != nil, bends: !named.isEmpty)
        (paint, tones, lit, toneCount, smooth, shine, deeper, farDeeper, shineFill, farShineFill) = try Self.painting(t, env)
        press = try Self.pressing(t)
        pressWritten = t.has("press")
        girth = wrapped != nil ? 0 : stations.map { s -> Double in
            switch s.ring {
            case .ellipse(let w, let d): max(w, d)
            case .radii(let r): 2 * (r.max() ?? 0)
            }
        }.max() ?? 0
        (pattern, farPattern) = try Self.patterning(t, env, hasFar: tones.far != nil)
        inside = try Self.insideColor(t, env)
        // The way its first ring's front is made square to the axis from: toward the viewer unless `front` says, which
        // an axis that runs toward the viewer needs, since no ring can face the way its axis runs.
        var front = Direction3.near
        if t.has("front") {
            guard let f = try? t.numbers("front", count: [3]), f.allSatisfy(\.isFinite), f.contains(where: { $0 != 0 }) else {
                throw LivenError("\(t.here("front")) is the way the mesh's front faces, three numbers `[x, y, z]` not all 0, in its part's space: degrees round it are counted from there")
            }
            if over != nil { throw LivenError("\(t.here("front")): a mesh grown from another fronts along its host's axis, and takes no `front`") }
            front = Direction3(f[0], f[1], f[2])
        }
        var spec = LoftSpec(axis: axis, stations: stations, around: around, steps: steps, front: front)
        // Its hollows toned: a relief sunk in it painted a tone deeper for each `hollow` px it stands under the
        // surface its rings give.
        if t.has("hollow") {
            let depth = try t.number("hollow") ?? 0
            guard depth.isFinite, depth >= 0 else {
                throw LivenError("\(t.here("hollow")) is the depth, px, a relief sunk in the mesh stands under its ringed surface for each tone deeper it is painted, 0 or more")
            }
            if over != nil { throw LivenError("\(t.here("hollow")): a mesh grown from another takes no relief, and so tones no hollow") }
            hollow = depth
            spec.hollow = depth
        }
        (spec.soften, spec.softenMap) = try Self.softening(t)
        // A plane the surface is cut by, what stands past it left out: an end left open on a slant.
        if t.has("cut") {
            guard let f = try? t.numbers("cut", count: [3]), f.allSatisfy(\.isFinite), f.contains(where: { $0 != 0 }) else {
                throw LivenError("\(t.here("cut")) is the way the part of the mesh a plane leaves out lies, three numbers `[x, y, z]` not all 0, in its part's space; `cut_at` is how far that way from the part's origin the plane stands")
            }
            if over != nil || !named.isEmpty { throw LivenError("\(t.here("cut")): a mesh grown from another, or one that bends through parts, is not cut by a plane yet") }
            let far = try t.number("cut_at") ?? 0
            let rim = try t.number("rim") ?? 0
            guard far.isFinite else { throw LivenError("\(t.here("cut_at")) is how far along `cut` from the part's origin the plane stands, px") }
            guard rim >= 0, rim.isFinite else { throw LivenError("\(t.here("rim")) is how thick the mesh reads at its cut's rim, px, 0 or more") }
            let way = simd_normalize(SIMD3(f[0], f[1], f[2]))
            var cut = LoftSpec.Cut(at: Point3(way.x * far, way.y * far, way.z * far), facing: Direction3(way.x, way.y, way.z), thick: rim)
            // A second plane: only what stands past both is left out.
            if t.has("cut_and") {
                guard let g = try? t.numbers("cut_and", count: [3]), g.allSatisfy(\.isFinite), g.contains(where: { $0 != 0 }) else {
                    throw LivenError("\(t.here("cut_and")) is the way a second plane looks, three numbers `[x, y, z]` not all 0, in the mesh's part's space: with it the mesh is left out only past both planes; `cut_and_at` is how far that way from the part's origin it stands")
                }
                let far2 = try t.number("cut_and_at") ?? 0
                guard far2.isFinite else { throw LivenError("\(t.here("cut_and_at")) is how far along `cut_and` from the part's origin the second plane stands, px") }
                let way2 = simd_normalize(SIMD3(g[0], g[1], g[2]))
                cut.alsoAt = Point3(way2.x * far2, way2.y * far2, way2.z * far2)
                cut.alsoFacing = Direction3(way2.x, way2.y, way2.z)
            } else if t.has("cut_and_at") {
                throw LivenError("\(t.here("cut_and_at")): `cut_and_at` goes with `cut_and`, a second plane a mesh is cut by, and this mesh gives none")
            }
            spec.cuts = [cut]
        } else {
            for key in ["cut_at", "rim", "cut_and", "cut_and_at"] where t.has(key) {
                throw LivenError("\(t.here(key)): `\(key)` goes with `cut`, the plane a mesh is cut by, and this mesh gives none")
            }
        }
        thick = nil
        place = nil
        if let wrapped {
            wrap = Wrapping(sources: wrapped.sources, bridge: wrapped.bridge, stations: wrapped.stations, spec: spec)
            bend = nil
            loft = nil
            mesh = SurfaceMesh(positions: [], normals: [], indices: [])
            return
        }
        if !named.isEmpty {
            let blend = try t.number("blend") ?? 1
            guard blend > 0, blend <= 1 else {
                throw LivenError("\(t.here("blend")) is how much of the stretch to either side of a joint its turn is spread over, more than 0 and at most 1")
            }
            bend = Bend(axis: points, spec: spec, blend: blend)
            loft = nil
            mesh = SurfaceMesh(positions: [], normals: [], indices: [])
            return
        }
        bend = nil
        do {
            let (lofted, surface) = try SurfaceCache.shared.mesh(for: spec)
            loft = lofted
            mesh = surface
        } catch {
            let words = "\(error)"
            let key = words.contains("axis") ? "axis" : words.contains("around") ? "around" : words.contains("steps") ? "steps" : "rings"
            throw LivenError("\(t.here(key)): \(words)")
        }
    }

    /// A mesh's `meld` and `into`, read with their refusals: `grown` for one grown from another by `over`, `bends`
    /// for one whose axis names parts.
    static func melding(_ t: Table, grown: Bool, bends: Bool) throws -> (meld: Double, into: String?) {
        let meld = try t.number("meld") ?? 0
        guard meld >= 0, meld.isFinite else {
            throw LivenError("\(t.here("meld")) is how far from its foot, px, a mesh grown from another is shaded into it, 0 or more")
        }
        let into = try t.string("into")
        if into != nil {
            if grown { throw LivenError("\(t.here("into")): a mesh grown from another is shaded into that one by `meld` alone, and takes no `into`") }
            if bends { throw LivenError("\(t.here("into")): a mesh that bends through parts is not shaded into one it crosses yet") }
            guard meld > 0 else { throw LivenError("\(t.here("into")): give `meld`, how far from where the two cross, px, this mesh is shaded into that one") }
        } else if !grown, t.has("meld") {
            throw LivenError("\(t.here("meld")): `meld` shades a mesh into the one it grows from or one it crosses, and this mesh grows from none and crosses none: give it `over` and `address`, or `into`")
        }
        return (meld, into)
    }

    /// A mesh's `[pattern]` in its tones, near and far; nil where it writes none.
    static func patterning(_ t: Table, _ env: Env, hasFar: Bool) throws -> (pattern: Pattern?, far: Pattern?) {
        // A lit mesh's material pattern is its finish's, not a second color laid by its address.
        if writesMaterialPattern(t) { return (nil, nil) }
        guard let written = try Pattern.Written(t) else { return (nil, nil) }
        guard case .color = try Fill.named(written.color, env.style, at: "`\(t.path).pattern.color`") else {
            throw LivenError("`\(t.path).pattern.color` is a color, a role or hex: a pattern is laid in flat tones of one color, and takes no gradient")
        }
        return (Pattern(written: written, ramp: try fills(t, patternRampKey, env.style)),
                try farFills(t, patternRampKey, env.style, hasFar: hasFar).map { Pattern(written: written, ramp: $0) })
    }

    /// The color a mesh's `inside` names, what its back faces are painted; nil where it writes none.
    static func insideColor(_ t: Table, _ env: Env) throws -> CGColor? {
        guard let word = try t.string("inside") else { return nil }
        guard case .color(let c) = try Fill.named(word, env.style, at: "`\(t.path).inside`") else {
            throw LivenError("\(t.here("inside")) is the color the mesh's inside is painted, seen through a hole in it, a role or hex, and takes no gradient")
        }
        return c
    }

    /// A mesh's `soften`: the distance, px, on its own surface its tones are worked from normals smoothed over, 0
    /// where it writes none. A mesh lofted on a grid takes it, from rings, bent through parts, wrapped, grown from
    /// another or written as rings in space; a slab and a shell refuse it where they are read. Written as the name of
    /// a `fn` of its member's `bingo` block it is a distance at each place, the map its member's read worked out and
    /// wrote onto its table (`BingoValues.softenGrid`).
    static func softening(_ t: Table) throws -> (distance: Double, map: SoftenMap?) {
        if let name = t.values["soften"] as? String {
            guard let map = t.values[softenGridKey] as? SoftenMap else {
                throw LivenError("\(t.here("soften")) names `\(name)`: a distance at each place is given by a `fn` of a cast member's `bingo` block, `fn \(name)(round, along)`, so the mesh is a shape of a member in depth")
            }
            return (0, map)
        }
        let soften = try t.number("soften") ?? 0
        guard soften >= 0, soften.isFinite else {
            throw LivenError("\(t.here("soften")) is the distance, px, on the mesh's surface its tones are smoothed over, so a bump smaller than it steps no tone, 0 or more, or the name of a `fn name(round, along)` that gives it at each place")
        }
        return (soften, nil)
    }

    /// The build key a mesh's `soften` map is written under where it names a `fn`; no file writes it.
    static let softenGridKey = "soften-grid"
    /// The places a `soften` function is worked out at on a mesh lofted along an axis: round it, and rows along it.
    static let softenAround = 64, softenRows = 65

    /// A mesh's `press`: how far it gives where it rests on its use's floor, in the floor's px, 0 where it writes none.
    static func pressing(_ t: Table) throws -> Double {
        let press = try t.number("press") ?? 0
        guard press >= 0, press.isFinite else {
            throw LivenError("\(t.here("press")) is how far the mesh gives where it rests on its use's floor, px, 0 or more")
        }
        return press
    }

    /// How a mesh is painted, either way it is made: its paint, always lit in two tones and always in one flat color;
    /// its tones; `lit`; how many tones and whether they blend; its shine; and its ramps as the build worked them out
    /// in the style as written (`MeshShape.ramps`), read here in the style it is made in, so a pulled mesh's tones
    /// are pulled, each a step deeper for its far tone.
    static func painting(_ t: Table, _ env: Env) throws -> (paint: Paint, tones: FormTones, lit: Double, toneCount: Int, smooth: Bool, shine: Double,
                                                            deeper: [Fill], farDeeper: [Fill]?, shineFill: Fill?, farShineFill: Fill?) {
        let lit = try t.number("lit") ?? 0.5
        guard (0...1).contains(lit) else { throw LivenError("\(t.here("lit")) is the share of a ball's width the light would fall on, from 0 to 1") }
        // A mesh is always lit in two tones: `lit` written or not.
        var values = t.values
        values["lit"] = lit
        let toned = Table(values, path: t.path, written: t.written)
        let paint = try Paint(toned, env, color: "blue")
        // A surface is painted in flat tones of one color: no gradient across it, and never left unfilled.
        switch paint.fill {
        case .color?: break
        case .gradient?: throw LivenError("\(t.here("color")): a `mesh` is painted in flat tones of one color, and takes no gradient")
        case nil: throw LivenError("\(t.here("fill")): a `mesh` is drawn by its surface, which is always filled")
        }
        let tones = try FormTones(toned, env, paint: paint, kind: "mesh")
        let count = try t.number("tones") ?? 2
        guard count == count.rounded(), abs(count) < 1e6 else { throw LivenError("\(t.here("tones")) is a whole number") }
        guard (2 ... Double(SurfacePaint.mostTones)).contains(count) else {
            throw LivenError("\(t.here("tones")) is how many tones the light steps a mesh in, a whole number from 2 to \(SurfacePaint.mostTones)")
        }
        try Self.readToneReach(t, env, tones: Int(count))
        let smooth = try t.bool("smooth")
        let shine = try t.number("shine") ?? 0
        guard (0...1).contains(shine) else {
            throw LivenError("\(t.here("shine")) is the width of a mesh's cap of shine, from 0 for none to 1 for the whole side facing the light")
        }
        let style = env.style, hasFar = tones.far != nil
        return (paint, tones, lit, Int(count), smooth, shine, try fills(t, rampKey, style), try farFills(t, rampKey, style, hasFar: hasFar),
                try fills(t, shineKey, style).first, try farFills(t, shineKey, style, hasFar: hasFar)?.first)
    }

    /// A mesh's `tone`: how many steps down its ramp every sample starts, a whole number 0 or more, 0 where unwritten.
    static func readToneStart(_ t: Table) throws -> Int {
        guard let tone = try t.number("tone") else { return 0 }
        guard tone >= 0, tone == tone.rounded(), tone < 1e6 else {
            throw LivenError("\(t.here("tone")) is how many steps down its tones every part of a mesh starts, a whole number 0 or more")
        }
        return Int(tone)
    }

    /// A mesh's `shaded`: how many steps deeper it is painted where another surface stands between it and the light,
    /// `true` for 1, `false` or 0 for none, so a param may turn it off, or 1 or 2; 0 where unwritten.
    static func readShaded(_ t: Table) throws -> Int {
        guard let v = t.values["shaded"] else { return 0 }
        if let n = Table.double(v), n == 0 || n == 1 || n == 2 { return Int(n) }
        if Table.double(v) == nil, let b = v as? Bool { return b ? 1 : 0 }
        throw LivenError("\(t.here("shaded")) is how many tones deeper a mesh is painted where another surface shades it from the light: true for one, false or 0 for none, or 1 or 2")
    }

    /// Refuses a `tone_reach` that is no color, or that a mesh of `tones` has no tone past its shade to reach.
    static func readToneReach(_ t: Table, _ env: Env, tones: Int) throws {
        guard t.has("tone_reach") else { return }
        guard let reach = t.values["tone_reach"] as? String else {
            throw LivenError("\(t.here("tone_reach")) is the color a mesh's deepest tone reaches, a role or hex")
        }
        if env.style.gradients[reach] != nil { throw LivenError("\(t.here("tone_reach")) is a color, a role or hex, not a gradient") }
        _ = try Fill.named(reach, env.style, at: t.here("tone_reach"))
        guard tones > 2 else {
            throw LivenError("\(t.here("tone_reach")) is the color a mesh's deepest tone past its shade reaches, and a mesh of \(tones) tones has none: give it `tones` of 3 or more")
        }
    }

    /// The fills of a ramp the build wrote onto the table at `key`.
    static func fills(_ t: Table, _ key: String, _ style: Style) throws -> [Fill] {
        try ((t.values[key] as? [String]) ?? []).map { try Fill.named($0, style, at: t.here(key)) }
    }

    /// The same ramp a step deeper, for a mesh with a far tone; nil for one with none.
    static func farFills(_ t: Table, _ key: String, _ style: Style, hasFar: Bool) throws -> [Fill]? {
        guard hasFar else { return nil }
        return try ((t.values[key] as? [String]) ?? []).map {
            try Fill.named(try Shade.of($0, depth: FormTones.farDepth, style: style), style, at: t.here(key))
        }
    }
}

extension MeshShape {
    /// A mesh's pattern: a second color laid by its address, `count` stripes along its axis, bands round it or
    /// checks of both, slid round by `turn` degrees, in its color's tones.
    struct Pattern {
        /// The pattern as its table writes it.
        struct Written {
            static let kinds: [String: SurfacePaint.Pattern.Kind] = ["stripes": .stripes, "bands": .bands, "checks": .checks]
            var kind: SurfacePaint.Pattern.Kind
            var count: Int
            var color: String
            var turn: Double

            /// The mesh's `[pattern]`, read with its refusals; nil where it writes none.
            init?(_ t: Table) throws {
                guard t.has("pattern") else { return nil }
                guard let p = try? t.table("pattern") else {
                    throw LivenError("\(t.here("pattern")) is a table, `{ kind, count, color, turn }`")
                }
                try p.only(["kind", "count", "color", "turn"])
                let name = try p.require("kind", try p.string("kind"))
                guard let kind = Self.kinds[name] else {
                    throw LivenError("\(p.here("kind")) is `stripes` along the axis, `bands` round it or `checks`, and `\(name)` is none of them")
                }
                let count = try p.require("count", try p.number("count"))
                guard count == count.rounded(), (1...64).contains(count) else {
                    throw LivenError("\(p.here("count")) is how many stripes, bands or checks of the pattern's color, a whole number from 1 to 64")
                }
                let color = try p.require("color", try p.string("color"))
                let turn = try p.number("turn") ?? 0
                guard turn.isFinite else { throw LivenError("\(p.here("turn")) is the degrees the pattern slides round") }
                self.kind = kind
                self.count = Int(count)
                self.color = color
                self.turn = turn
            }
        }

        var written: Written
        /// Its color and its deeper tones, as many as the mesh's.
        var ramp: [Fill]
    }

    /// The keys the build writes onto a mesh's table, which no file writes: its tones past its shade, its pattern's
    /// tones and its shine's color, each as hex in the style as written.
    static let rampKey = "tone-ramp", patternRampKey = "pattern-ramp", shineKey = "shine-color"

    /// A mesh's table with its ramps worked out (`rampKey`, `patternRampKey`, `shineKey`), under a light of
    /// `amount` and `strength`: tone k of its color k times `amount` deep by `Shade`, as its shade is one time, or
    /// where it writes a `shade`, that shade k - 1 times `amount` deep; its pattern's color and that color's tones by
    /// the same rule; and its shine its color tinted toward its `-shine` role, or `cream` where the style names none,
    /// by the light's strength. A key a mesh writes wrongly is left for the mesh to refuse.
    static func ramps(_ t: Table, amount: Double, strength: Double, style: Style) throws -> Table {
        guard t.values["fill"] as? Bool != false, let color = t.values["color"] == nil ? "blue" : t.values["color"] as? String,
              style.gradients[color] == nil else { return t }
        let count = (t.values["tones"].flatMap(Table.double)).flatMap { $0 == $0.rounded() && (2...Double(SurfacePaint.mostTones)).contains($0) ? Int($0) : nil } ?? 2
        var values = t.values
        // A mesh that tones its hollows holds tones past its own for them: five in all up to five, else twelve.
        let hollowed = (t.values["hollow"].flatMap(Table.double) ?? 0) > 0
        values[rampKey] = try deeper(color, shade: t.values["shade"] as? String, reach: t.values["tone_reach"] as? String, own: count,
                                     tones: hollowed ? SurfacePaint.hollowRamp(tones: count) : count, amount: amount, style: style)
        if let pattern = try? Pattern.Written(t), style.gradients[pattern.color] == nil, let first = try? style.hex(pattern.color) {
            values[patternRampKey] = try [first] + (1 ..< count).map { try Shade.of(pattern.color, depth: Double($0) * amount, style: style) }
        }
        if let shine = t.values["shine"].flatMap(Table.double), shine > 0 {
            values[shineKey] = [try shineColor(color, strength: strength, style: style)]
        }
        return Table(values, path: t.path, written: t.written)
    }

    /// `color`'s tones past its shade, as hex, for a ramp of `tones`: from the color, or from a written `shade`. With
    /// a `reach`, the mesh's `own` tones divide evenly in OKLab from its shade to that color, its last tone the reach,
    /// and the spare tones a hollow mesh holds past them step deeper from the reach by `Shade`.
    static func deeper(_ color: String, shade: String?, reach: String? = nil, own: Int? = nil, tones: Int, amount: Double, style: Style) throws -> [String] {
        guard tones > 2 else { return [] }
        let own = own ?? tones
        if let reach, style.gradients[reach] == nil, own > 2, let last = try? style.hex(reach) {
            let written = shade.flatMap { style.gradients[$0] == nil ? $0 : nil }
            let first = try written.map { try style.hex($0) } ?? Shade.of(color, depth: amount, style: style)
            let even = try (2 ..< own).map { try Shade.between(first, last, share: Double($0 - 1) / Double(own - 2)) }
            return try even + (own ..< max(own, tones)).map { try Shade.of(reach, depth: Double($0 - own + 1) * amount, style: style) }
        }
        if let shade, style.gradients[shade] == nil {
            return try (2 ..< tones).map { try Shade.of(shade, depth: Double($0 - 1) * amount, style: style) }
        }
        return try (2 ..< tones).map { try Shade.of(color, depth: Double($0) * amount, style: style) }
    }

    /// `color`'s shine, as hex: tinted toward its `-shine` role where the style names one, or `cream`, by `strength`.
    static func shineColor(_ color: String, strength: Double, style: Style) throws -> String {
        let toward = !color.hasPrefix("#") && style.has("\(color)-shine") ? "\(color)-shine" : "cream"
        let mixed = Ink.mix(rgb(try style.hex(color)), rgb(try style.hex(toward)), min(max(strength, 0), 1))
        let k = Ink.components(mixed)
        return Shade.write(SIMD3(k[0], k[1], k[2]), alpha: nil)
    }
}

extension Scene {
    /// The `frame` keys a mesh takes: its paint, its order, how far it gives on its floor and, for a cage, its points.
    /// Its rings are fixed when the movie is read.
    static let meshFrameKeys = ["color", "opacity", "z", "press", "points"]
    /// The keys a mesh does not take besides those no form takes: it is drawn by its surface, with no line. A slab,
    /// extruded from `d`, stands in its part by `at` and `side`.
    static let meshRefused = ["stroke", "stroke_width", "draw", "radius", "side", "at", "size"]
    static let slabKeys = ["side", "at"]

    /// Refuses, when the shape is read, what a mesh does not take.
    static func checkMesh(_ t: Table) throws {
        try MeshShape.checkCage(t)
        try MeshShape.checkFree(t)
        try MeshShape.checkWrap(t)
        let shell = MeshShape.writesShell(t), slab = t.has("d") && !shell
        // A mesh's own `cast`, the meshes a mesh of rings in space is set down on, is `checkFree`'s to refuse.
        for key in formRefused + meshRefused where t.has(key) && key != "cast" && !(slab && slabKeys.contains(key)) && !(shell && (key == "edge" || key == "op")) {
            throw LivenError("\(t.here(key)): a `mesh` is drawn by its surface where its part stands, and takes no `\(key)`")
        }
        for key in ["through", "joins", "closed"] where t.has(key) && !shell {
            throw LivenError("\(t.here(key)): `\(key)` writes a shell's region, which lies `over` a mesh at an `address`; a slab is extruded from its path `d`")
        }
        if t.has("meld"), shell || slab {
            throw LivenError("\(t.here("meld")): `meld` shades a mesh grown from another into it; \(shell ? "a shell comes down to its host by its `edge`" : "a slab grows from nothing")")
        }
        let pressed = shell ? "a shell is pressed with the mesh it lies on, by its host's `press`, and takes none of its own"
                            : "a mesh grown from another is pressed with it, by its host's `press`, and takes none of its own"
        if let frame = t.values["frame"] as? [String: Any] {
            for key in frame.keys.sorted() where !meshFrameKeys.contains(key) {
                throw LivenError("`\(t.path).frame.\(key)`: a `mesh` is lofted once when the movie is read, so its `frame` takes \(meshFrameKeys.dropLast().joined(separator: ", ")) and, for a cage, `points`")
            }
            if frame["points"] != nil, !MeshShape.writesCage(t) {
                throw LivenError("`\(t.path).frame.points` moves the points of a mesh written as a `cage`, and this mesh has none")
            }
            if t.has("over"), frame["press"] != nil {
                throw LivenError("`\(t.path).frame.press`: \(pressed)")
            }
        }
        if t.has("over"), t.has("press") {
            throw LivenError("\(t.here("press")): \(pressed)")
        }
    }

    /// Refuses a mesh under a `clip` or a `trace`: its surface is not cut by either.
    static func checkMeshMasks(actors: [Actor], groups: [Actor], here: (Int) -> String) throws {
        for (n, a) in actors.enumerated() where a.shape is MeshShape {
            var up = a.parent
            while let g = up {
                if groups[g].clip != nil || groups[g].trace != nil {
                    throw LivenError("\(here(n)) stands in `\(groups[g].name)`, which has a \(groups[g].clip != nil ? "`clip`" : "`trace`"): a mesh is drawn by its surface and is not cut by a `clip` or a `trace` yet")
                }
                up = groups[g].parent
            }
        }
    }

    /// The lofted meshes a scene has sampled for the size they are drawn at, by shape and step, each made once, bare
    /// and, for a lit mesh with `occlusion`, opened (`Scene.opened`).
    final class SizedKeep {
        private struct Key: Hashable {
            var shape: Int
            var step: Int
            var opened: Bool
        }

        private let lock = NSLock()
        private var kept: [Key: Rooted?] = [:]

        /// The shapes sampled for some step so far.
        var shapes: Set<Int> {
            lock.lock()
            defer { lock.unlock() }
            return Set(kept.keys.map(\.shape))
        }

        func answer(_ n: Int, step: Int, opened: Bool = false, _ make: () -> Rooted?) -> Rooted? {
            let key = Key(shape: n, step: step, opened: opened)
            lock.lock()
            if let known = kept[key] {
                lock.unlock()
                return known
            }
            lock.unlock()
            let made = make()
            lock.lock()
            defer { lock.unlock() }
            if let known = kept[key] { return known }
            kept[key] = .some(made)
            return made
        }
    }

    /// A lock lofted where it grows: its surface in its part's space, its axis carried from its root's frame.
    struct Rooted {
        /// The loft the surface was made from; nil for a cage alone, which has none (`cage`). Every reader a cage
        /// reaches unwraps it; the readers of a relief's, a lock's, a shell's or a join's host read it bare, since a
        /// cage takes none of those and is refused them when it is read.
        var loft: Loft!
        var mesh: SurfaceMesh
        /// For a mesh whose axis names parts, what bends it in each frame.
        var bent: Bent? = nil
        /// For a shell, the shell made on `loft`, its host's: `mesh` is its surface, and `bent` what bends its host.
        var shell: Shell? = nil
        /// For a mesh with carried regions, what carries them in each frame; for a shell, what carries its host's.
        var carried: Carried? = nil
        /// For a cage, its points as they rest and what it is smoothed by (`Scene.CageMade`): `mesh` is its surface
        /// at level one, and `sized` smooths it to the level its drawn size needs.
        var cage: CageMade? = nil
    }

    /// A mesh lofted through its member's joints at rest: the rig's index of its own part, of each part its axis
    /// names and of the parent of the first, each named joint's share of the axis, and the inverse of each named
    /// part's world at rest, and of that parent's, in the mesh's part's space, so a part's place now times it is the
    /// place its stretch is carried to from rest; and its axis at rest as `spine`, the middle of its ring at each of
    /// `Bent.spineSteps` shares, with `reach`, the farthest any vertex stands from the spine at its own share, so a box
    /// round the spine as it bends, grown by `reach`, holds the mesh however it bends.
    struct Bent {
        var part: Int
        var parts: [Int]
        var alongs: [Double]
        var fromRest: [Transform3]
        var before: Int?
        var beforeFromRest: Transform3
        var blend: Double
        var spine: [Point3] = []
        var reach: Double = 0

        /// The shares the spine is sampled at, less one.
        static let spineSteps = 64

        /// The spine and its reach of `mesh`, lofted as `loft`: each ring's middle the mean of eight points round it.
        static func spine(of loft: Loft, mesh: SurfaceMesh) -> (spine: [Point3], reach: Double) {
            let spine = (0 ... spineSteps).map { k -> Point3 in
                let along = Double(k) / Double(spineSteps)
                let sum = (0 ..< 8).reduce(SIMD3<Double>.zero) { $0 + loft.point(at: SurfaceAddress(along, Double($1) * 45)).vector }
                return Point3(sum / 8)
            }
            var reach = 0.0
            for (p, a) in zip(mesh.positions, mesh.addresses) {
                let u = min(max(Double(a.x), 0), 1) * Double(spineSteps)
                let k = min(Int(u), spineSteps - 1)
                let middle = spine[k].mixed(with: spine[k + 1], by: u - Double(k))
                reach = max(reach, middle.distance(to: Point3(Double(p.x), Double(p.y), Double(p.z))))
            }
            return (spine, reach)
        }

        /// The box in the mesh's part's space that holds the mesh bent by `bones`: the spine bent, each share by its
        /// own place, grown by `reach` and by half the longest step between two bent samples, which the spine between
        /// them cannot stray past by more.
        func box(_ bones: SurfaceBones) -> Box3? {
            let bent = spine.indices.map { bones.bent(spine[$0], along: Double($0) / Double(Bent.spineSteps)) }
            guard let box = Box3(holding: bent) else { return nil }
            let step = zip(bent, bent.dropFirst()).reduce(0.0) { max($0, $1.0.distance(to: $1.1)) }
            let grow = SIMD3<Double>(repeating: reach + step / 2)
            return Box3(Point3(box.min.vector - grow), Point3(box.max.vector + grow))
        }
    }

    /// Each mesh whose axis names parts, lofted once in its part's space through the named joints as its member's
    /// skeleton rests, every turn none, and shared through the cache by every use whose numbers are the same. The
    /// named parts run down one chain from the mesh's own part or below it, in the order written; anything else is
    /// refused, the chain named.
    static func bentMeshes(actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig], table: (Int) -> Table) throws -> [Int: Rooted] {
        var out: [Int: Rooted] = [:]
        for n in places.keys.sorted() {
            guard let place = places[n], place.over == nil, let bend = (actors[n].shape as? MeshShape)?.bend, let rig = useRigs[place.use] else { continue }
            let t = table(n)
            let joints = rig.skeleton.joints
            func below(_ j: Int, _ top: Int) -> Bool {
                var up = joints[j].parent
                while let p = up {
                    if p == top { return true }
                    up = joints[p].parent
                }
                return false
            }
            func name(_ j: Int) -> String { j < rig.names.count ? "`\(rig.names[j])`" : "part \(j)" }
            let rest = rig.skeleton.worlds(root: .identity, turns: [])
            guard let intoPart = rest[place.part].inverse else { continue }
            var axis: [Point3] = [], parts: [Int] = [], named: [Int] = []
            for (k, point) in bend.axis.enumerated() {
                switch point {
                case .at(let p):
                    axis.append(p)
                case .joint(let word):
                    guard let j = rig.names.firstIndex(of: word) else {
                        throw LivenError("`\(t.path).axis[\(k)]` names `\(word)`, which is no part of its member: its parts are \(rig.names.map { "`\($0)`" }.joined(separator: ", "))")
                    }
                    let chain = (parts.first == place.part ? parts : [place.part] + parts).map(name).joined(separator: " → ")
                    if let last = parts.last {
                        guard below(j, last) else {
                            throw LivenError("`\(t.path).axis[\(k)]` names `\(word)`, which does not hang below \(name(last)): an axis through parts runs down one chain, here \(chain)")
                        }
                    } else if j != place.part, !below(j, place.part) {
                        throw LivenError("`\(t.path).axis[\(k)]` names `\(word)`, which is neither the mesh's own part \(name(place.part)) nor below it: an axis through parts runs down one chain from there")
                    }
                    parts.append(j)
                    named.append(k)
                    axis.append((intoPart * rest[j]).moved(.origin))
                    if parts.count > 1, axis[axis.count - 1].distance(to: axis[axis.count - 2]) < 1e-6 {
                        throw LivenError("`\(t.path).axis[\(k)]` names `\(word)`, whose joint stands where \(name(parts[parts.count - 2]))'s does: a bend needs a stretch between two joints")
                    }
                }
            }
            var spec = bend.spec
            spec.axis = axis
            let loft: Loft, mesh: SurfaceMesh
            do {
                (loft, mesh) = try SurfaceCache.shared.mesh(for: spec)
            } catch {
                throw LivenError("\(t.here("axis")): laid through its parts at rest, \(error)")
            }
            let alongs = named.map { loft.share(atAxisPoint: $0) }
            for i in alongs.indices.dropFirst() where !(alongs[i] > alongs[i - 1]) {
                throw LivenError("`\(t.path).axis[\(named[i])]` names `\(rig.names[parts[i]])`, whose joint stands where \(name(parts[i - 1]))'s does: a bend needs a stretch between two joints")
            }
            let before = joints[parts[0]].parent
            let fromRest = parts.map { (intoPart * rest[$0]).inverse ?? .identity }
            let beforeFromRest = (intoPart * (before.map { rest[$0] } ?? .identity)).inverse ?? .identity
            let (spine, reach) = Bent.spine(of: loft, mesh: mesh)
            out[n] = Rooted(loft: loft, mesh: mesh, bent: Bent(part: place.part, parts: parts, alongs: alongs, fromRest: fromRest,
                                                             before: before, beforeFromRest: beforeFromRest, blend: bend.blend,
                                                             spine: spine, reach: reach))
        }
        return out
    }

    /// The most locks a chain may grow through, each from the one before.
    static let rootChain = 8

    /// Each lock's, each shell's, each relief's and each region's host, by shape index: the mesh of its own part whose
    /// `id` its `over` names. A lock grows from a mesh lofted from rings or from a shell; a shell lies on, a relief
    /// shapes and a region is carried on a mesh lofted from rings, never a slab, a shell or a relief. A loop and a
    /// chain longer than `rootChain` are refused, naming the chain.
    static func meshRoots(actors: [Actor], places: inout [Int: FormPlace], table: (Int) -> Table) throws {
        let locks = actors.indices.filter {
            places[$0] != nil && ((actors[$0].shape as? MeshShape)?.over != nil || actors[$0].shape is ReliefShape || actors[$0].shape is RegionShape)
        }
        func name(_ n: Int) -> String { (table(n).values["id"] as? String).map { "`\($0)`" } ?? "`\(table(n).path)`" }
        for n in locks {
            // A relief and a region are found and held to their host alike, and differ only in the words.
            let region = actors[n].shape as? RegionShape
            let relief: (over: String, of: [String], address: SurfaceAddress, what: String, does: String)?
            if let r = actors[n].shape as? ReliefShape {
                relief = (r.over, r.of, r.address, "relief", "shapes")
            } else if let region {
                relief = (region.over, region.of, region.address, "region", "is carried on")
            } else {
                relief = nil
            }
            let t = table(n), over = relief?.over ?? (actors[n].shape as! MeshShape).over!
            let host = places.keys.sorted().first { m in
                guard m != n, places[m]?.over == nil, actors[m].parent == actors[n].parent, let id = table(m).values["id"] as? String else { return false }
                return id == over || id.hasSuffix("/" + over)
            }
            guard let host else {
                if let relief {
                    throw LivenError("\(t.here("over")) names `\(over)`, which is no mesh's `id` in the \(relief.what)'s own part: a \(relief.what) \(relief.does) a mesh of its part")
                }
                throw LivenError("\(t.here("over")) names `\(over)`, which is no mesh's `id` in the lock's own part: a mesh grows from a mesh of its part")
            }
            let hostMesh = actors[host].shape as? MeshShape
            if hostMesh?.cage != nil {
                // A relief re-lays its host's rows and columns, and a region and a shell are cut on its grid: a cage
                // has neither.
                if let relief {
                    throw LivenError("\(t.here("over")) names `\(over)`, a cage: a \(relief.what) is laid on its host's rows and columns, which a cage has none of; lay it on a mesh lofted from rings")
                }
                if (actors[n].shape as! MeshShape).shell != nil {
                    throw LivenError("\(t.here("over")) names `\(over)`, a cage: a shell is cut on its host's rows and columns, which a cage has none of; lay it on a mesh lofted from rings")
                }
                // A lock grows from a place on the cage's chart, its frame the chart's two ways on the surface there
                // and the normal.
                let caged = hostMesh!.cage!
                guard caged.charted else {
                    throw LivenError("\(t.here("over")) names `\(over)`, a cage with no chart: a mesh grows from a cage at a place on its chart, so give its `cage` the `seams` it is cut along (`seams = []` for one that lies flat uncut)")
                }
                if (actors[n].shape as! MeshShape).meld > 0 {
                    throw LivenError("\(t.here("meld")): a mesh grown from a cage is not shaded into it; `meld` shades a mesh grown from a mesh lofted from rings")
                }
                places[n]?.root = host
                places[n]?.chart = try Scene.chartAddress(t, caged)
                continue
            }
            // Over a loft the address is `[along, around]`, read with the mesh; one it could not read is refused here.
            if relief == nil, (actors[n].shape as! MeshShape).address == nil {
                throw LivenError("\(t.here("address")) is `[along, around]`: the share of the host's axis from 0 to 1, and degrees from its front")
            }
            let lofted = hostMesh.map { $0.loft != nil || $0.bend != nil || $0.wrap != nil || $0.free != nil } ?? false
            if let relief {
                guard lofted, hostMesh?.shell == nil, !(actors[host].shape is ReliefShape), !(actors[host].shape is RegionShape) else {
                    let what = hostMesh?.shell != nil ? "a shell" : hostMesh?.thick != nil ? "a mesh extruded from a path `d`" : "a `\(actors[host].kind)`"
                    throw LivenError("\(t.here("over")) names `\(over)`, \(what): a \(relief.what) \(relief.does) only a mesh lofted from rings")
                }
                // A lock grown from a shell lies off its host's surface, where no region of the host reaches.
                if region != nil, let root = places[host]?.root, (actors[root].shape as? MeshShape)?.shell != nil {
                    throw LivenError("\(t.here("over")) names `\(over)`, a mesh grown from a shell: a region is carried only on a mesh lofted from rings")
                }
                places[n]?.root = host
                // A relief's or a region's outline built from art is built from art laid on its own host at its own
                // address.
                if !relief.of.isEmpty {
                    for (i, m) in actors[n].operands.enumerated() where places[m]?.over != host || places[m]?.address != relief.address {
                        throw LivenError("`\(t.path).of[\(i)]` names `\(i < relief.of.count ? relief.of[i] : "")`, which is not art over `\(over)` at the \(relief.what)'s `address`: a \(relief.what)'s region is built from art laid on the mesh it \(region != nil ? "lies on" : "shapes"), at its own address")
                    }
                }
                continue
            }
            if (actors[n].shape as! MeshShape).shell != nil {
                guard lofted else {
                    let what = hostMesh?.shell != nil ? "a shell" : hostMesh?.thick != nil ? "a mesh extruded from a path `d`" : "a `\(actors[host].kind)`"
                    throw LivenError("\(t.here("over")) names `\(over)`, \(what): a shell lies only on a mesh lofted from rings")
                }
            } else if !lofted, hostMesh?.shell == nil {
                throw LivenError("\(t.here("over")) names `\(over)`, a `\(actors[host].kind)`: a mesh grows only from a mesh lofted from rings or a shell")
            }
            places[n]?.root = host
            // A shell's region built from art is built from art laid on its own host at its own address.
            if let keys = (actors[n].shape as! MeshShape).shell, !keys.of.isEmpty {
                let address = (actors[n].shape as! MeshShape).address
                for (i, m) in actors[n].operands.enumerated() where places[m]?.over != host || places[m]?.address != address {
                    throw LivenError("`\(t.path).of[\(i)]` names `\(i < keys.of.count ? keys.of[i] : "")`, which is not art over `\(over)` at the shell's `address`: a shell's region is built from art laid on the mesh it lies on, at its own address")
                }
            }
        }
        for n in locks {
            var chain = [n], up = places[n]?.root
            while let h = up {
                if chain.contains(h) {
                    throw LivenError("\(table(n).here("over")): the meshes \((chain + [h]).map(name).joined(separator: " → ")) grow from one another in a loop")
                }
                chain.append(h)
                if chain.count > rootChain + 1 {
                    throw LivenError("\(table(n).here("over")): the meshes \(chain.map(name).joined(separator: " → ")) grow from one another more than \(rootChain) deep")
                }
                up = places[h]?.root
            }
        }
    }

    /// How many hosts a lock grows from up to a mesh that grows from none.
    static func rootDepth(_ n: Int, _ places: [Int: FormPlace]) -> Int {
        var depth = 0, up = places[n]?.root
        while let h = up, depth <= rootChain { depth += 1; up = places[h]?.root }
        return depth
    }

    /// Each lock lofted in its part's space, hosts before their locks: its axis carried through its root's frame at
    /// its address on its host as lofted, and its first ring's front along the root's way along the host. A lock grown
    /// from a shell is rooted on the shell's host at its address and stood out along the host's normal there by the
    /// shell's height, so it starts at the shell's surface. A shell whose region is built by `op` is made from
    /// `regions`, and waits, with whatever grows from it, where that holds none for it: the scene builds the regions
    /// once it can pose their art (`shellRegions`), and makes these again.
    ///
    /// A mesh that wraps others is made after every mesh it reads: the meshes neither a wrap nor grown from one are
    /// made first, then each wrap from its `wraps` sources (`Scene.wrapped`), then the wraps' own reliefs, regions,
    /// shells and locks as any loft's are. A wrap one of whose sources waits waits with it. A mesh of rings in space
    /// that lands a ring is made beside the wraps, from its `lands` sources (`Scene.landed`), and what lies on it
    /// or grows from it after; one that is cast is made there too, from its `casts` sources, cast before it is landed.
    static func rootedMeshes(actors: [Actor], places: [Int: FormPlace], bent: [Int: Rooted], carried: [Int: Carried] = [:], table: (Int) -> Table,
                             regions: [Int: CGPath] = [:], wraps: [Int: [Int]] = [:], lands: [Int: [[Int]]] = [:], casts: [Int: [Int]] = [:],
                             cages: [Int: CageSources] = [:], useRigs: [Int: UseRig] = [:]) throws -> [Int: Rooted] {
        let locks = places.keys.filter { places[$0]?.root != nil }.sorted { (rootDepth($0, places), $0) < (rootDepth($1, places), $1) }
        var out = bent
        for (n, c) in carried where out[n] != nil { out[n]!.carried = c }
        // A host with reliefs or carried regions is lofted again with them before anything lies on it or grows from
        // it: a mesh grown from none here, and a lock as soon as it is grown.
        let reliefs = reliefSpecs(actors: actors, places: places, regions: regions)
        let carriedSpecs = try regionSpecs(actors: actors, places: places, regions: regions, reliefs: reliefs, table: table)
        let relievable = Set(reliefs.keys).union(carriedSpecs.keys)
        // Whether lock `n` grows from a cage, or from a lock that does.
        func onCage(_ n: Int) -> Bool {
            var up = places[n]?.root, steps = 0
            while let h = up, steps <= rootChain {
                if (actors[h].shape as? MeshShape)?.cage != nil { return true }
                up = places[h]?.root
                steps += 1
            }
            return false
        }
        // Each lock grown from a cage, hosts first: rooted in the frame the cage's chart gives at its place
        // (`cageRoot`), and each lock grown from it as any lock is. One whose place is off the chart or on a seam is
        // left for `checkChartArt` to refuse by name.
        func growOnCages() throws {
            for n in locks where onCage(n) {
                guard let lock = actors[n].shape as? MeshShape, let host = places[n]?.root else { continue }
                if var keys = lock.shell {
                    // A shell on a lock that grows from a cage, made on the lock as on any loft.
                    if !keys.of.isEmpty {
                        guard let region = regions[n] else { continue }
                        keys.path = region
                    }
                    guard let hostLoft = out[host]?.loft, let address = lock.address else { continue }
                    do {
                        out[n] = try shellRooted(keys, at: address, on: hostLoft, bent: out[host]?.bent, carried: out[host]?.carried)
                    } catch {
                        throw LivenError("\(table(n).here(WrittenRegion.key(table(n)))): \(error)")
                    }
                    continue
                }
                guard let own = lock.loft else { continue }
                var spec: LoftSpec
                if let made = out[host]?.cage {
                    guard let root = cageRoot(n, made: made, places: places) else { continue }
                    spec = own.spec.rooted(at: root.frame)
                } else {
                    guard let hostLoft = out[host]?.loft, let address = lock.address else { continue }
                    spec = own.spec.rooted(on: hostLoft, at: address)
                    if lock.meld > 0 { spec.meld = LoftSpec.Meld(reach: lock.meld, address: address, host: hostLoft) }
                }
                do {
                    let (loft, mesh) = try SurfaceCache.shared.mesh(for: spec)
                    out[n] = Rooted(loft: loft, mesh: mesh, carried: carried[n])
                } catch {
                    throw LivenError("\(table(n).here("address")): grown from there, \(error)")
                }
                try relieve(n)
            }
        }
        func relieved(_ host: Int, _ base: Rooted) throws -> Rooted {
            let r = reliefs[host] ?? ([], []), c = carriedSpecs[host] ?? ([], [])
            return try Scene.relieved(base, reliefs: r.reliefs, specs: r.specs, regions: c.regions, carriedSpecs: c.specs, carried: carried[host], table: table)
        }
        func relieve(_ host: Int) throws {
            guard relievable.contains(host) else { return }
            let base: Rooted
            if let made = out[host] { base = made } else if let mesh = actors[host].shape as? MeshShape, let loft = mesh.loft { base = Rooted(loft: loft, mesh: mesh.mesh) } else { return }
            out[host] = try relieved(host, base)
        }
        // One pass over the meshes `member` holds: hosts relieved, meshes shaded into one they cross, locks grown.
        func rootedPass(_ member: (Int) -> Bool) throws {
            // The hosts grown from nothing are relieved across the cores, each a loft of its own that reads no other;
            // the first refusal in host order is the one thrown, as one thread would have thrown it.
            let hosts: [(n: Int, base: Rooted)] = relievable.sorted().compactMap { host in
                guard member(host), places[host]?.root == nil else { return nil }
                if let made = out[host] { return (host, made) }
                if let mesh = actors[host].shape as? MeshShape, let loft = mesh.loft { return (host, Rooted(loft: loft, mesh: mesh.mesh)) }
                return nil
            }
            let relievedHosts = Cores.each(hosts.count, workers: Cores.workers) { k in
                Result { try relieved(hosts[k].n, hosts[k].base) }
            }
            for (k, made) in relievedHosts.enumerated() { out[hosts[k].n] = try made.get() }
            // Meshes shaded into one they cross, each from the other as lofted before either is shaded, so two that
            // name each other meet in one tone.
            var joined: [Int: Rooted] = [:]
            for n in places.keys.sorted() where member(n) {
                guard let mesh = actors[n].shape as? MeshShape, let name = mesh.into else { continue }
                let t = table(n)
                if name.hasPrefix(holderWord) {
                    throw LivenError("\(t.here("into")) names `\(name)`, a mesh of the member that holds this one: a mesh is shaded only into a mesh of its own member; a cage is shaded into its holder's by its own `into`")
                }
                func named(_ m: Int, _ name: String) -> Bool {
                    guard let id = table(m).values["id"] as? String else { return false }
                    return id == name || id.hasSuffix("/" + name)
                }
                // Its host: a mesh of its own part, then of the parts above it in its use's skeleton, nearest
                // first, then one in a part below that names this mesh back, so two across parts may meet halfway.
                let own = places[n]!
                let joints = useRigs[own.use]?.skeleton.joints ?? []
                var above: [Int] = []
                var up = own.part < joints.count ? joints[own.part].parent : nil
                while let p = up, !above.contains(p) { above.append(p); up = joints[p].parent }
                let candidates = places.keys.sorted().filter { m in
                    m != n && places[m]?.use == own.use && places[m]?.over == nil && places[m]?.root == nil && named(m, name)
                }
                func below(_ m: Int) -> Bool {
                    var p = places[m].flatMap { $0.part < joints.count ? joints[$0.part].parent : nil }
                    var steps = 0
                    while let q = p, steps <= joints.count { if q == own.part { return true }; p = joints[q].parent; steps += 1 }
                    return false
                }
                let found = candidates.first { actors[$0].parent == actors[n].parent }
                    ?? above.lazy.compactMap { part in candidates.first { places[$0]?.part == part && actors[$0].parent != actors[n].parent } }.first
                    ?? candidates.first { m in below(m) && ((actors[m].shape as? MeshShape)?.into.map { named(n, $0) } ?? false) }
                if let m = found, wraps[m] != nil {
                    throw LivenError("\(t.here("into")) names `\(name)`, a mesh that wraps others: a mesh is not shaded into a wrapped mesh yet")
                }
                if let m = found, lands[m] != nil {
                    throw LivenError("\(t.here("into")) names `\(name)`, which lands a ring on other meshes: a mesh is not shaded into a mesh that is landed yet")
                }
                if let m = found, (actors[m].shape as? MeshShape)?.cage != nil {
                    throw LivenError("\(t.here("into")) names `\(name)`, a cage: a mesh is not shaded into a cage; the cage is shaded into this mesh by naming it in its own `into`")
                }
                if let m = found, casts[m] != nil {
                    throw LivenError("\(t.here("into")) names `\(name)`, which is cast onto other meshes: a mesh is not shaded into a mesh that is cast yet")
                }
                guard let m = found, let other = actors[m].shape as? MeshShape, other.thick == nil, other.shell == nil, let otherLoft = out[m]?.loft ?? other.loft else {
                    throw LivenError("\(t.here("into")) names `\(name)`, which is no mesh lofted from rings in this mesh's own part or a part above it")
                }
                guard out[m]?.bent == nil else { throw LivenError("\(t.here("into")) names `\(name)`, which bends through parts: a mesh is not shaded into one that bends yet") }
                // A host that carries regions is joined as it stands written, at rest: where this mesh crosses a
                // carried region the blended normals are the rest pose's.
                guard let base = out[n] ?? mesh.loft.map({ Rooted(loft: $0, mesh: mesh.mesh) }), let baseLoft = base.loft else { continue }
                let mutual = other.into.map { own in named(n, own) } ?? false
                var spec = baseLoft.spec
                // A host in another part is joined at rest: placed into this mesh's part space by the member's
                // skeleton with every turn none, as a wrap's sources are.
                var place = Transform3.identity
                if let theirs = places[m], theirs.part != own.part, let rig = useRigs[own.use] {
                    let rest = rig.skeleton.worlds(root: .identity, turns: [])
                    if own.part < rest.count, theirs.part < rest.count, let into = rest[own.part].inverse { place = into * rest[theirs.part] }
                }
                spec.joins = [LoftSpec.Join(reach: mesh.meld, share: mutual ? 0.5 : 1, host: otherLoft, place: place)]
                do {
                    let (loft, surface) = try SurfaceCache.shared.mesh(for: spec)
                    joined[n] = Rooted(loft: loft, mesh: surface, carried: base.carried)
                } catch {
                    throw LivenError("\(t.here("into")): shaded into `\(name)`, \(error)")
                }
            }
            for (n, made) in joined { out[n] = made }
            for n in locks where member(n) {
                if actors[n].shape is ReliefShape || actors[n].shape is RegionShape { continue }
                // A lock grown from a cage, or from one that is, is grown once the cages are made.
                if onCage(n) { continue }
                let lock = actors[n].shape as! MeshShape, host = places[n]!.root!
                if var keys = lock.shell {
                    if !keys.of.isEmpty {
                        guard let region = regions[n] else { continue }
                        keys.path = region
                    }
                    guard let hostLoft = out[host]?.loft ?? (actors[host].shape as? MeshShape)?.loft, let address = lock.address else { continue }
                    do {
                        out[n] = try shellRooted(keys, at: address, on: hostLoft, bent: out[host]?.bent, carried: out[host]?.carried)
                    } catch {
                        throw LivenError("\(table(n).here(WrittenRegion.key(table(n)))): \(error)")
                    }
                    continue
                }
                // A lock on a shell that waits for its region waits with it.
                if (actors[host].shape as? MeshShape)?.shell != nil, out[host] == nil { continue }
                guard let hostLoft = out[host]?.loft ?? (actors[host].shape as? MeshShape)?.loft, let address = lock.address, let own = lock.loft else { continue }
                var spec = own.spec.rooted(on: hostLoft, at: address)
                if let shell = out[host]?.shell {
                    if lock.meld > 0 {
                        throw LivenError("\(table(n).here("meld")): a mesh grown from a shell is not shaded into it yet; `meld` shades a mesh grown from a mesh lofted from rings")
                    }
                    let off = hostLoft.pointAndNormal(at: address).1 * shell.height(at: address)
                    spec.axis = spec.axis.map { Point3($0.vector + off) }
                }
                if lock.meld > 0 { spec.meld = LoftSpec.Meld(reach: lock.meld, address: address, host: hostLoft) }
                do {
                    let (loft, mesh) = try SurfaceCache.shared.mesh(for: spec)
                    out[n] = Rooted(loft: loft, mesh: mesh, carried: carried[n])
                } catch {
                    throw LivenError("\(table(n).here("address")): grown from there, \(error)")
                }
                try relieve(n)
            }
        }
        let family = wrapFamily(places: places, wraps: Set(wraps.keys).union(lands.keys).union(casts.keys))
        try rootedPass({ !family.contains($0) })
        // A cage's points land only on meshes that pass makes, so each cage is made now and a wrap, a landing or a
        // cast after it may read one.
        try makeCages(cages, actors: actors, places: places, useRigs: useRigs, into: &out)
        try growOnCages()
        guard !family.isEmpty else {
            joinCages(cages, actors: actors, places: places, useRigs: useRigs, into: &out)
            try checkChartArt(actors: actors, places: places, out: out, table: table)
            return out
        }
        for n in wraps.keys.sorted() {
            if let made = try wrapped(n, sources: wraps[n]!, actors: actors, places: places, useRigs: useRigs, out: out, carried: carried[n], table: table) {
                out[n] = made
            }
        }
        for n in Set(lands.keys).union(casts.keys).sorted() {
            if let made = try landed(n, cast: casts[n], sources: lands[n] ?? [], actors: actors, places: places, useRigs: useRigs, out: out, carried: carried[n],
                                     table: table) {
                out[n] = made
            }
        }
        try rootedPass(family.contains)
        // A cage's join reads the meshes it names as made, the wraps, landings and casts among them.
        joinCages(cages, actors: actors, places: places, useRigs: useRigs, into: &out)
        try checkChartArt(actors: actors, places: places, out: out, table: table)
        return out
    }

    /// How lock `n` rides a host that bends, in `pose`: the one place the bent host's surface is carried to at the
    /// address the lock, or the lock it grows from, grows at, so the lock stays whole and follows its place; over a
    /// cage, its frame on the cage's surface as its points stand at `t` and its carriers carry it (`cageRide`). Nil
    /// for a lock whose hosts do not bend or move, and for any other mesh.
    func meshRide(_ n: Int, pose: SkeletonPose, at t: Double? = nil) -> Transform3? {
        var at = n, steps = 0
        while let host = formPlaces[at]?.root, steps <= Scene.rootChain {
            if let rooted = rootedMeshes[host], rooted.cage != nil { return cageRide(at, host: host, rooted: rooted, pose: pose, at: t) }
            if let rooted = rootedMeshes[host], let hostLoft = rooted.loft, rooted.bent != nil || rooted.carried != nil {
                guard let address = (actors[at].shape as? MeshShape)?.address, let bones = Scene.surfaceBones(rooted, pose: pose) else { return nil }
                // Riding whole: the axis place and the carriers blended by the shares at its address, its foot
                // carried exactly where the surface carries it.
                let shares = hostLoft.carriedShares([SIMD2(Float(address.along), Float(address.around))])?.first ?? .none
                let place = bones.place(at: address.along, shares: shares, foot: hostLoft.point(at: address))
                return Transform3(turn: place.turn, move: place.move)
            }
            at = host
            steps += 1
        }
        return nil
    }

    /// The use whose band a use's surfaces are painted in under the flat camera: its outermost holder.
    func outermostUse(_ u: Int) -> Int {
        var use = u, steps = 0
        while let h = useRigs[use]?.holder, steps <= useRigs.count {
            use = h.use
            steps += 1
        }
        return use
    }

    /// The lofted mesh `n` sampled for `step` of the size it is drawn at: its loft, its surface and, where it bends,
    /// what bends it. The written sampling is a floor: where the loft as written stands within a quarter px of the
    /// picture of its smooth surface it is the one made when the movie was read, and else the same spec sampled
    /// finer, made once a step and kept. A surface with relief is always lofted again for its step, its grid laid closer
    /// over each relief within the same quarter px. Nil for a mesh that is not lofted.
    func sized(_ n: Int, step: Int) -> Rooted? {
        guard let bare = sizedBare(n, step: step) else { return nil }
        guard let finish = (actors[n].shape as? MeshShape)?.finish, finish.occlusion > 0 else { return bare }
        return sizedKept.answer(n, step: step, opened: true) {
            var made = bare
            made.mesh = opened(n, bare.mesh, step: step, reach: finish.reach)
            return made
        }
    }

    /// Mesh `n` sampled for `step` as `sized` gives it, with no open shares cast: what every cast is made against.
    func sizedBare(_ n: Int, step: Int) -> Rooted? {
        sizedKept.answer(n, step: step) {
            guard let mesh = actors[n].shape as? MeshShape else { return nil }
            // A cage smoothed to the level the step needs, from its points as they rest.
            if mesh.cage != nil {
                guard var made = rootedMeshes[n], let cage = made.cage else { return nil }
                made.mesh = cage.mesh(step: step)
                return made
            }
            if var keys = mesh.shell {
                // A shell on its host as the host is sampled for the step, its region cut for the step too.
                guard let made = rootedMeshes[n], let root = formPlaces[n]?.root, let address = mesh.address else { return nil }
                if !keys.of.isEmpty, let region = made.shell?.spec.path { keys.path = region }
                guard let host = sizedBare(root, step: step), let hostLoft = host.loft,
                      let sizedShell = try? Scene.shellRooted(keys, at: address, on: hostLoft, bent: host.bent, carried: host.carried, step: step) else { return made }
                return sizedShell
            }
            let base: Rooted
            if let rooted = rootedMeshes[n] { base = rooted } else if let loft = mesh.loft { base = Rooted(loft: loft, mesh: mesh.mesh) } else { return nil }
            return Scene.sampled(base, tolerance: 0.25 / Double(max(step, 1)))
        }
    }

    /// A lofted mesh sampled to stand within `tolerance` px of its smooth surface: its written sampling a floor, and
    /// its grid laid closer over each relief within the same tolerance. The base where it already stands within it,
    /// or where the finer loft cannot be made.
    static func sampled(_ base: Rooted, tolerance: Double) -> Rooted {
        guard let written = base.loft else {
            // A cage smoothed to the level whose sag stands within the tolerance, a quarter px over the step it gives.
            guard let cage = base.cage else { return base }
            var sized = base
            sized.mesh = cage.mesh(step: Int((0.25 / max(tolerance, 1e-6)).rounded(.up)))
            return sized
        }
        let sampling = written.sampling(within: tolerance)
        // A surface with relief has its grid laid closer over each relief, within the same tolerance.
        let within = written.spec.reliefs.isEmpty ? 0 : tolerance
        // The steps a stretch are written only where they differ, so an even sampling is the spec it always was.
        let each = sampling.each.allSatisfy({ $0 == sampling.steps }) ? [] : sampling.each
        // Each relief's region is flattened within a share of the same tolerance, never coarser than it was written.
        var reliefs = written.spec.reliefs
        if within > 0 {
            for i in reliefs.indices { reliefs[i].tolerance = min(reliefs[i].tolerance, tolerance / ReliefShape.flattening) }
        }
        guard sampling.around != written.spec.around || sampling.steps != written.spec.steps || each != written.spec.stepsEach
            || within != written.spec.within || reliefs != written.spec.reliefs else { return base }
        var spec = written.spec
        spec.around = sampling.around
        spec.steps = sampling.steps
        spec.stepsEach = each
        spec.within = within
        spec.reliefs = reliefs
        guard let (loft, surface) = try? SurfaceCache.shared.mesh(for: spec) else { return base }
        var sized = Rooted(loft: loft, mesh: surface, bent: base.bent, carried: base.carried)
        if sized.bent != nil { (sized.bent!.spine, sized.bent!.reach) = Bent.spine(of: loft, mesh: surface) }
        return sized
    }

    /// Mesh `mesh` in part `part` of use `use` as it is drawn: its box on the picture from its bounds' eight corners,
    /// nearest of them its nearness, and its surface placed by the part's world, a slab's stood in it by its `at` and
    /// `side` and a lock on a host that bends carried by `ride`. A mesh that bends takes its bounds from its spine as
    /// it stands (`Bent.box`). Nil where a corner is at or behind the eye.
    func meshDrawn(_ mesh: MeshShape, rooted: Rooted?, use: Int, part: Transform3, ride: Transform3? = nil, pose: SkeletonPose, light: Direction3?, lens: FormLens,
                   step: Int = 1, finish: SurfacePaint.Lit? = nil, slab: SurfaceMesh? = nil, morph: (morph: SurfaceMorph, amounts: [Float])? = nil,
                   isFar: (Double?, Double) -> Bool,
                   press: (SurfaceMesh, SurfaceBones?, Transform3) -> SurfacePress? = { _, _, _ in nil }) -> FormDrawn? {
        let surface = rooted?.mesh ?? slab ?? mesh.mesh
        let bones = rooted.flatMap { Scene.surfaceBones($0, pose: pose) }
        // A cage blended between its shapes stands in the box its blend holds now, not its base's.
        let blended = morph.map { $0.morph.bounds(amounts: $0.amounts) }
        var bounds = rooted?.bent.flatMap { bent in bones.flatMap { bent.box($0) } } ?? blended ?? rooted?.loft?.bounds ?? mesh.loft?.bounds ?? surface.bounds
        // A surface that carries regions: every carried point is a blend of its axis place's image and its carriers',
        // so the union of their boxes holds it.
        if rooted?.carried != nil, let bones, let rest = blended ?? rooted?.loft?.bounds ?? rooted?.mesh.bounds {
            for carrier in bones.carriers {
                let corners = rest.corners.map { carrier.applied(to: $0) }
                bounds = corners.reduce(bounds) { Box3(Point3(simd_min($0.min.vector, $1.vector)), Point3(simd_max($0.max.vector, $1.vector))) }
            }
        }
        let placed = mesh.place.map { part * $0 } ?? part
        let solid = ride.map { placed * $0 } ?? placed
        // Pressed on its floor it spreads at its foot: its box grown by the most it bulges, in its own space.
        let pressed = press(surface, bones, solid)
        if let pressed {
            let f = SIMD3(pressed.floor.x, pressed.floor.y, pressed.floor.z), scale = simd_length(f)
            if scale > 0 {
                let grow = SIMD3<Double>(repeating: pressed.share * pressed.give / scale)
                bounds = Box3(Point3(bounds.min.vector - grow), Point3(bounds.max.vector + grow))
            }
        }
        var seen: [CGPoint] = [], near = Double.infinity
        for corner in bounds.corners {
            guard let sc = lens.seen(solid.moved(corner)) else { return nil }
            seen.append(sc.point)
            near = min(near, sc.w)
        }
        let x0 = seen.map(\.x).min()!, x1 = seen.map(\.x).max()!, y0 = seen.map(\.y).min()!, y1 = seen.map(\.y).max()!
        let far = isFar(mesh.tones.far, near)
        var drawn = FormDrawn(shape: mesh, w: x1 - x0, h: y1 - y0, transform: CGAffineTransform(translationX: (x0 + x1) / 2, y: (y0 + y1) / 2),
                              path: nil, near: near, sheet: near, away: nil, paint: far ? mesh.tones.farPaint ?? mesh.paint : mesh.paint)
        drawn.shade = far ? mesh.tones.farShade ?? mesh.tones.shade : mesh.tones.shade
        drawn.deeper = far ? mesh.farDeeper ?? mesh.deeper : mesh.deeper
        drawn.shineFill = far ? mesh.farShineFill ?? mesh.shineFill : mesh.shineFill
        drawn.solid = solid
        drawn.surface = FormDrawn.Surface(mesh: surface, threshold: 1 - 2 * mesh.lit, toWorld: solid, light: light ?? .near, band: outermostUse(use))
        drawn.surface?.smooth = mesh.smooth
        drawn.surface?.toneStart = mesh.toneStart
        drawn.surface?.shaded = mesh.shaded
        drawn.surface?.shine = mesh.shine
        drawn.surface?.bones = bones
        drawn.surface?.lit = finish
        drawn.surface?.press = pressed
        drawn.surface?.inside = mesh.inside
        drawn.surface?.edgeLine = mesh.edgeLine
        if mesh.hollow > 0 { drawn.surface?.hollow = mesh.toneCount }
        drawn.surface?.step = step
        drawn.surface?.morph = morph?.morph
        drawn.surface?.amounts = morph?.amounts ?? []
        if let pattern = far ? mesh.farPattern ?? mesh.pattern : mesh.pattern {
            let ramp = pattern.ramp.compactMap { fill -> CGColor? in if case .color(let c) = fill { c } else { nil } }
            drawn.surface?.pattern = SurfacePaint.Pattern(kind: pattern.written.kind, count: pattern.written.count, turn: pattern.written.turn, ramp: ramp)
        }
        return drawn
    }

    /// Mark `n` laid on mesh `over` as flat art about `address`, as it is drawn at `t`: its outline in its own px, as
    /// its pose in its part places it, filled, cut fine and lifted onto the mesh's surface (`SurfaceArt`), placed where
    /// the mesh is and a hair nearer, so it paints after its mesh, over it, and is hidden where the mesh is between it
    /// and the eye. Its box on the picture is its lifted art's. Over a shell its address is one of the shell's host,
    /// and it is lifted onto the host and stood off it by the shell's height at each corner.
    func meshArtDrawn(_ n: Int, over: Int, mesh: MeshShape, form: FormDrawn, address: SurfaceAddress, at t: Double, lens: FormLens) -> FormDrawn? {
        guard let solid = form.solid, let surface = form.surface, let (own, _) = self.pose(actors[n], t),
              let outlined = framedShape(actors[n], own) as? Outlined, let flat = meshArtOutline(n, at: t),
              let under = risenSized(over, step: surface.step, at: t), let underLoft = under.loft else { return nil }
        // Over a shell, the loft is the shell's host's, and the art stands off it by the shell's height.
        // On a host a `frame.rise` moves, the art is lifted on the host as written, kept as any art at rest is, and
        // carried onto the surface as it stands in the frame (`Loft.restood(art:)`), which costs a sum a corner.
        let written = sized(over, step: surface.step) ?? under
        guard let loft = written.loft else { return nil }
        let shell = under.shell
        // Cut within a quarter px of the picture, where each part of it lies (`SurfaceArt.lift`).
        let tolerance = 0.25 / Double(surface.step)
        // Kept by the cache where its flat outline has stopped, and lifted for this frame alone where it still moves.
        let keep = meshArtRests(n, at: t)
        let step = surface.step
        return artDrawn(n, mesh: mesh, form: form, paint: outlined.paint, flat: flat, solid: solid, surface: surface, lens: lens) {
            let triangles = $0
            if keep { return underLoft.restood(art: SurfaceCache.shared.art(triangles: triangles, on: loft, at: address, tolerance: tolerance, keep: true, over: shell)) }
            // Art a formula moves stands still in most frames: lifted again only where its outline is not last frame's.
            return underLoft.restood(art: movingArtKept.answer(n, step: step, triangles: triangles) {
                SurfaceCache.shared.art(triangles: triangles, on: loft, at: address, tolerance: tolerance, keep: false, over: shell)
            })
        }
    }

    /// Mark `n` laid flat on a slab's front face (`face` 1) or its back (-1) as it is drawn at `t`: its outline in the
    /// slab's own px, written as the slab's path is, set a quarter px off the face. Nil while the face is turned from
    /// the eye, so it hides with the slab.
    func slabArtDrawn(_ n: Int, mesh: MeshShape, form: FormDrawn, face: Double, at t: Double, lens: FormLens) -> FormDrawn? {
        guard let thick = mesh.thick, let solid = form.solid, let surface = form.surface, let (own, _) = self.pose(actors[n], t),
              let outlined = framedShape(actors[n], own) as? Outlined, let flat = meshArtOutline(n, at: t) else { return nil }
        let z = face * (thick / 2 + ExtrusionSpec.artLift)
        let normal = solid.applied(to: Direction3(0, 0, face))
        guard normal.dot(lens.toward(solid.moved(Point3(0, 0, z)))) > 0 else { return nil }
        let keep = meshArtRests(n, at: t)
        return artDrawn(n, mesh: mesh, form: form, paint: outlined.paint, flat: flat, solid: solid, surface: surface, lens: lens) {
            SurfaceCache.shared.faceArt(triangles: $0, z: z, keep: keep)
        }
    }

    /// Art `n` over mesh `mesh` as it is drawn, from its flat outline `flat` and `paint`: its fill and its stroke each
    /// cut flat at the art's own scale, in its part's px, and laid on the surface by `lay`; placed where the mesh is
    /// and a hair nearer, so it paints after its mesh, over it, and is hidden where the mesh is between it and the eye.
    /// Its box on the picture is its laid art's, or on a mesh that bends, which carries it by the mesh's own bones,
    /// the mesh's box, which holds it however it bends.
    func artDrawn(_ n: Int, mesh: MeshShape, form: FormDrawn, paint: Paint, flat: CGPath, solid: Transform3, surface: FormDrawn.Surface, lens: FormLens,
                  lay: ([Tessellator.Point]) -> SurfaceMesh) -> FormDrawn? {
        // Toned art over a lit mesh that casts its open shares is lit as its mesh is, so it is darkened where its mesh
        // is: it takes its mesh's shares at the nearest point under it (`Occlusion.carried`).
        let shared = formPlaces[n]?.toned == true && (surface.lit?.occlusion ?? 0) > 0 && surface.mesh.openShare != nil
        func lifted(_ triangles: [Tessellator.Point]) -> SurfaceMesh? {
            guard !triangles.isEmpty else { return nil }
            let laid = lay(triangles)
            return shared ? Occlusion.carried(onto: laid, from: surface.mesh) : laid
        }
        // Cut for the size it is drawn at: a quarter px of the picture, in its part's px.
        let tolerance = 0.25 / Double(surface.step)
        let filled = paint.fill == nil ? nil : lifted(TessellationCache.shared.fill(flat, rule: .winding, tolerance: tolerance))
        let stroked = paint.stroke == nil || paint.width <= 0 ? nil
            : lifted(TessellationCache.shared.stroke(flat, StrokeStyle(width: paint.width, cap: paint.cap, join: paint.join, dash: paint.dash), lineSpace: nil, tolerance: tolerance))
        guard let art = filled ?? stroked else { return nil }
        var box = (w: form.w, h: form.h, transform: form.transform)
        if surface.bones == nil {
            var seen: [CGPoint] = []
            for corner in art.bounds.corners + (filled == nil ? [] : stroked?.bounds.corners ?? []) {
                guard let sc = lens.seen(solid.moved(corner)) else { return nil }
                seen.append(sc.point)
            }
            let x0 = seen.map(\.x).min()!, x1 = seen.map(\.x).max()!, y0 = seen.map(\.y).min()!, y1 = seen.map(\.y).max()!
            box = (x1 - x0, y1 - y0, CGAffineTransform(translationX: (x0 + x1) / 2, y: (y0 + y1) / 2))
        }
        var drawn = FormDrawn(shape: actors[n].shape!, w: box.w, h: box.h, transform: box.transform,
                              path: nil, near: form.near - 1e-6, sheet: form.sheet, away: nil, paint: paint)
        drawn.solid = solid
        // Toned art takes its mesh's step, smoothing and shine, in its own color's tones: a patch of the mesh's color
        // in the mesh's own, so it is the mesh's tones exactly, and any other color in its tones worked out by
        // `Shade` under its light as a mesh's are.
        let toned = formPlaces[n]?.toned == true
        if toned {
            if case .color(let own)? = paint.fill, case .color(let host)? = form.paint?.fill, Ink.components(own) != Ink.components(host),
               let tones = try? artTones(own, count: mesh.toneCount, light: actors[n].light) {
                drawn.shade = .color(tones.shade)
                drawn.deeper = tones.deeper.map { .color($0) }
                drawn.shineFill = form.shineFill == nil ? nil : .color(tones.shine)
            } else {
                drawn.shade = form.shade
                // A mesh that tones its hollows holds tones past its own, which art on it is not stepped through.
                drawn.deeper = Array(form.deeper.prefix(max(0, mesh.toneCount - 2)))
                drawn.shineFill = form.shineFill
            }
        }
        drawn.surface = FormDrawn.Surface(mesh: art, threshold: toned ? surface.threshold : 0, toWorld: surface.toWorld, light: surface.light, band: surface.band,
                                          art: true, toned: toned, filled: filled != nil, stroke: filled == nil ? nil : stroked)
        drawn.surface?.bones = surface.bones
        // Pressed with its mesh against the same floor: it stands in its mesh's space, so the floor's row is its own.
        drawn.surface?.press = surface.press
        drawn.surface?.step = surface.step
        // The surfaces it lies on, as this frame paints them: its mesh's, and over a shell the shell's host's too.
        drawn.surface?.host = [surface.mesh] + surface.host
        drawn.surface?.hostMorph = surface.morph
        drawn.surface?.hostAmounts = surface.amounts
        if toned {
            drawn.surface?.smooth = surface.smooth
            drawn.surface?.toneStart = surface.toneStart
            drawn.surface?.shaded = surface.shaded
            drawn.surface?.shine = surface.shine
            // Over a lit mesh it is lit as its host is, smooth in its own color.
            drawn.surface?.lit = surface.lit
        }
        return drawn
    }

    /// Toned art's own tones in `color`, its shade, its tones past it to make `count` and its shine, by `Shade` and
    /// the shine's rule under `light` (the manner's fixed light where it has none), as a mesh's are worked out.
    func artTones(_ color: CGColor, count: Int, light: SceneLight?) throws -> (shade: CGColor, deeper: [CGColor], shine: CGColor) {
        let lit = light ?? SceneLight.panel(style: env.style)
        let k = Ink.components(color)
        let hex = Shade.write(SIMD3(k[0], k[1], k[2]), alpha: nil)
        let shade = rgb(try Shade.of(hex, depth: lit.amount, style: env.style))
        let deeper = try MeshShape.deeper(hex, shade: nil, tones: count, amount: lit.amount, style: env.style).map { rgb($0) }
        return (shade, deeper, rgb(try MeshShape.shineColor(hex, strength: lit.shine, style: env.style)))
    }

    /// Art whose flat outline a formula moves, as it was lifted last, by art and drawn step: such art is asked for in
    /// every frame, since its formula may move it in any, and in most its outline is the one the frame before lifted,
    /// so the lift is kept while the triangles asked for are the same. Two lifts an art, its fill's and its line's;
    /// a frame that moves it replaces both, so this holds no more than the cache's own unkept art would have made in
    /// one frame.
    final class MovingArtKeep {
        private struct Key: Hashable {
            var art: Int
            var step: Int
        }

        private let lock = NSLock()
        private var kept: [Key: [(triangles: [SIMD2<Float>], mesh: SurfaceMesh)]] = [:]

        func answer(_ art: Int, step: Int, triangles: [SIMD2<Float>], _ make: () -> SurfaceMesh) -> SurfaceMesh {
            let key = Key(art: art, step: step)
            lock.lock()
            if let known = kept[key]?.first(where: { $0.triangles == triangles }) {
                lock.unlock()
                return known.mesh
            }
            lock.unlock()
            let made = make()
            lock.lock()
            defer { lock.unlock() }
            var slots = kept[key] ?? []
            slots.append((triangles, made))
            if slots.count > 2 { slots.removeFirst() }
            kept[key] = slots
            return made
        }
    }

    /// Whether art `n`'s flat outline has stopped by `t`, past the last stir of it and of its operands and its clip
    /// (`RestPoses.artFlat`). Nothing is known at rest before the rest poses are made.
    func meshArtRests(_ n: Int, at t: Double) -> Bool {
        guard let settle = restPoses?.artFlat[n] else { return false }
        return t > settle
    }

    /// The flat outline of art `n` over a mesh at `t`, in its part's space about its address: its own outline as its
    /// pose places it, or for a path built by `op` its operands' combined, and cut to its `clip`'s, all art at the same
    /// address, so the surface lifts one outline. Nil where any of them is not posed.
    func meshArtOutline(_ n: Int, at t: Double, depth: Int = 0) -> CGPath? {
        guard depth <= actors.count else { return nil }
        let a = actors[n]
        let rule = (a.shape as? PathShape)?.rule ?? .winding
        var flat: CGPath
        if let op = (a.shape as? PathShape)?.op, !a.operands.isEmpty {
            var parts: [(path: CGPath, rule: CGPathFillRule)] = []
            for m in a.operands {
                guard let part = meshArtOutline(m, at: t, depth: depth + 1) else { return nil }
                parts.append((part, (actors[m].shape as? PathShape)?.rule ?? .winding))
            }
            flat = PathShape.combine(op, parts)
        } else {
            guard let (own, _) = pose(a, t), let outlined = framedShape(a, own) as? Outlined,
                  let placed = Scene.placed(outlined.outline(w: own.w, h: own.h), by: own) else { return nil }
            flat = placed
        }
        if let c = a.clip {
            guard let clip = meshArtOutline(c, at: t, depth: depth + 1) else { return nil }
            flat = PathShape.combine(.intersect, [(flat, rule), (clip, (actors[c].shape as? PathShape)?.rule ?? .winding)])
        }
        return flat
    }

    /// A drawn mesh's one mark: its surface in its color and its tones as the frame `f` paints them, its shine and
    /// its pattern; art in its color alone, or toned in its color's tones stepped as its mesh is, its fill and then
    /// its stroke. A `frame.color` on a mesh carries its tones and its shine with it.
    static func meshOps(_ surface: FormDrawn.Surface, _ drawn: FormDrawn, _ f: ShapeFrame) throws -> [PaintOp] {
        guard let own = drawn.paint?.at(f) else { return [] }
        var shade: CGColor?
        if !surface.art, let dark = f.tint?.dark { shade = dark } else if case .color(let c)? = drawn.shade { shade = c }
        func flat(_ fill: Fill?) -> CGColor? { if case .color(let c)? = fill { c } else { nil } }
        let deeper = (!surface.art ? f.tint?.deeper : nil) ?? drawn.deeper.compactMap(flat)
        let shine = ((!surface.art ? f.tint?.shine : nil) ?? flat(drawn.shineFill)).flatMap { surface.shine > 0 ? SurfacePaint.Shine(color: $0, width: surface.shine) : nil }
        func painted(_ mesh: SurfaceMesh, _ color: CGColor) -> PaintOp {
            var paint = SurfacePaint(color: color, shade: surface.art && !surface.toned ? nil : shade ?? color, threshold: surface.threshold,
                                     deeper: deeper, smooth: surface.smooth, shine: shine, pattern: surface.art ? nil : surface.pattern,
                                     art: surface.art, toWorld: surface.toWorld, light: surface.light, band: surface.band, bones: surface.bones, press: surface.press, inside: surface.art ? nil : surface.inside)
            // The tones past the mesh's own are its hollows': art on it is stepped through the mesh's own alone.
            if let own = surface.hollow {
                let spare = max(0, deeper.count - (own - 2))
                if surface.art { paint.deeper = Array(deeper.dropLast(spare)) } else { paint.hollow = spare }
            }
            paint.toneStart = surface.toneStart
            paint.shaded = surface.shaded
            if surface.art { paint.host = surface.host; paint.hostMorph = surface.hostMorph; paint.hostAmounts = surface.hostAmounts }
            if !surface.art || surface.toned { paint.lit = surface.lit }
            if !surface.art { paint.morph = surface.morph; paint.amounts = surface.amounts; paint.edgeLine = surface.edgeLine?.painted(toWorld: surface.toWorld) }
            return .surface(mesh, paint)
        }
        var ops: [PaintOp] = []
        if surface.filled, case .color(let color)? = own.fill { ops.append(painted(surface.mesh, color)) }
        if surface.art, let line = surface.stroke ?? (surface.filled ? nil : surface.mesh), case .color(let color)? = own.stroke { ops.append(painted(line, color)) }
        return ops
    }
}
