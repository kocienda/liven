import CoreGraphics
import Foundation
import LivenEngine
import simd

/// A carried region: part of a lofted mesh's own surface that a part of its member carries, written as a relief is,
/// by `over`, the `id` of the mesh it lies on in its own part, an `address` on that mesh, and its region, a path `d`
/// flat about the address as art is (x px around, y px down the axis), written `through` points or the outline of the
/// art `of` names, or built by `op` from the outlines of several, or, with `width`, everything within half that width
/// of the open line `d` or `through` (`WrittenRegion`). Its `carrier` names the part that carries it, one hanging below
/// the mesh's own part; a point of the mesh goes wholly with that part past `lip` inside the region's edge, not at all
/// outside it, and in between by the share a relief's edge falls by, its `edge` a `wall`, a `round` or, unless written,
/// a `taper`. Its `seam` names an open relief over the same mesh whose hole its edge may run through, so it carries
/// wholly right up to that hole's rim. A region draws nothing of its own, takes no paint and never moves: it is
/// gathered onto its host's loft before the host is lofted (`Scene.rootedMeshes`), and only its carrier moves.
struct RegionShape: Form {
    /// None: a region is painted as the surface of the mesh it lies on.
    let paint: Paint
    let over: String
    let address: SurfaceAddress
    /// The region or the line as written in `d` or `through`; for a region built from art, empty until the scene
    /// builds it.
    let path: CGPath
    let evenOdd: Bool
    /// For a line, its width; nil for a region.
    let width: Double?
    let edge: ShellSpec.Edge
    /// The width from its edge over which the region's share rises to whole, px; 0 for a wall.
    let lip: Double
    /// The name of the part that carries it.
    let carrier: String
    /// The `id` of the open relief its edge may run through.
    let seam: String?
    let op: PathShape.Op?
    let of: [String]

    /// The region's spec on its host, its region `region` where the scene built one by `op`.
    func spec(region: CGPath? = nil, carrier: Int, seam: Int?) -> CarriedRegionSpec {
        let shape = region ?? path
        let written: ReliefSpec.Region = width.map { ReliefSpec.line(shape, width: $0) } ?? ReliefSpec.area(shape, evenOdd: evenOdd)
        return CarriedRegionSpec(address: address, region: written, edge: edge, lip: lip, tolerance: ReliefShape.tolerance, carrier: carrier, seam: seam)
    }

    init(_ t: Table, _ env: Env) throws {
        paint = try Paint(Table([:], path: t.path), env, color: nil)
        if t.has("of"), t.has("width") {
            throw LivenError("\(t.here("width")): a region built from art is filled as its art is, and takes no `width`")
        }
        if let w = try t.number("width") {
            guard w > 0, w.isFinite else { throw LivenError("\(t.here("width")) is how wide the band along the line is, px, more than 0") }
            if t.has("rule") { throw LivenError("\(t.here("rule")): a region along a line by `width` fills no outline, and takes no `rule`") }
            width = w
        } else {
            width = nil
        }
        let region = try WrittenRegion.read(t, what: "region", line: width != nil)
        op = region.op
        of = region.of
        path = region.path
        evenOdd = region.evenOdd
        over = try t.require("over", try t.string("over"))
        guard t.has("address") else {
            throw LivenError("`\(t.path)` lies on the mesh `over` names: give it `address = [along, around]`, the share of that mesh's axis from 0 to 1 and degrees from its front")
        }
        guard let a = try? t.numbers("address", count: [2]), a.allSatisfy(\.isFinite), (0...1).contains(a[0]) else {
            throw LivenError("\(t.here("address")) is `[along, around]`: the share of the host's axis from 0 to 1, and degrees from its front")
        }
        let turned = a[1].truncatingRemainder(dividingBy: 360)
        address = SurfaceAddress(a[0], turned < 0 ? turned + 360 : turned)
        let word = try t.string("edge") ?? ShellSpec.Edge.taper.rawValue
        guard let edge = ShellSpec.Edge(rawValue: word) else {
            throw LivenError("\(t.here("edge")) is how the region's share falls to its edge, wall, round or taper, not `\(word)`")
        }
        self.edge = edge
        if edge == .wall {
            if t.has("lip") {
                throw LivenError("\(t.here("lip")): `lip` is the width a `round` or a `taper` falls over, and a `wall` carries whole to its edge")
            }
            lip = 0
        } else {
            guard let lip = try t.number("lip") else {
                throw LivenError("`\(t.path)` is a region with a `\(edge.rawValue)` edge: give it `lip`, the width from its edge, px, over which it comes to be carried whole")
            }
            guard lip > 0, lip.isFinite else { throw LivenError("\(t.here("lip")) is the width from its edge over which the region comes to be carried whole, px, more than 0") }
            self.lip = lip
        }
        guard let carrier = try t.string("carrier"), !carrier.isEmpty else {
            throw LivenError("`\(t.path)` is a region: give it `carrier`, the name of the part of its member that carries it")
        }
        self.carrier = carrier
        seam = try t.string("seam")
    }
}

extension Scene {
    /// The keys of a shape a region takes besides its own: it stands where its host's surface is and never moves, so
    /// nothing places it, paints it or moves it, `frame` among them.
    static let regionShapeKeys: Set<String> = ["kind", "like", "id", "in", "hide", "lock", "each", "over", "address"]

    /// Refuses, when the shape is read, what a region does not take.
    static func checkRegion(_ t: Table) throws {
        for key in shapeKeys where t.has(key) && !regionShapeKeys.contains(key) {
            throw LivenError("\(t.here(key)): a region is part of the surface of the mesh `over` names, carried by its `carrier`, and takes no `\(key)`")
        }
    }

    /// The parts a host's regions are carried by, each once, in the order its regions first name them: a region's
    /// carrier index is its place here.
    static func carrierNames(of host: Int, actors: [Actor], places: [Int: FormPlace]) -> [(region: Int, carrier: String)] {
        places.keys.sorted().compactMap { n in
            guard places[n]?.root == host, let region = actors[n].shape as? RegionShape else { return nil }
            return (n, region.carrier)
        }
    }

    /// Each host's regions' specs, by the host's shape index, in the order they are written: each region's carrier
    /// the index of its part among the host's carriers, and its seam the index of the open relief its `seam` names
    /// among the host's reliefs as `reliefs` holds them. A host whose reliefs or regions are built from art not yet in
    /// `regions` is left out, and lofted as it is until it is. More than `SurfaceBones.mostCarriers` parts is refused.
    static func regionSpecs(actors: [Actor], places: [Int: FormPlace], regions: [Int: CGPath], reliefs: [Int: (reliefs: [Int], specs: [ReliefSpec])],
                            table: (Int) -> Table) throws -> [Int: (regions: [Int], specs: [CarriedRegionSpec])] {
        var out: [Int: (regions: [Int], specs: [CarriedRegionSpec])] = [:]
        var waiting: Set<Int> = []
        var carriers: [Int: [String]] = [:]
        // A host one of whose reliefs waits for its art waits whole, so a seam's index counts its reliefs as lofted.
        let reliefHosts = Set(places.keys.filter { actors[$0].shape is ReliefShape }.compactMap { places[$0]?.root })
        for n in places.keys.sorted() {
            guard let region = actors[n].shape as? RegionShape, let host = places[n]?.root else { continue }
            if reliefHosts.contains(host), reliefs[host] == nil {
                waiting.insert(host)
                continue
            }
            var built: CGPath?
            if !region.of.isEmpty {
                guard let made = regions[n] else {
                    waiting.insert(host)
                    continue
                }
                built = made
            }
            let t = table(n)
            var names = carriers[host] ?? []
            let carrier = names.firstIndex(of: region.carrier) ?? names.count
            if carrier == names.count {
                names.append(region.carrier)
                carriers[host] = names
                if names.count > SurfaceBones.mostCarriers {
                    throw LivenError("\(t.here("carrier")): the regions over `\(region.over)` are carried by \(names.count) parts, and a mesh carries regions by at most \(SurfaceBones.mostCarriers)")
                }
            }
            var seam: Int?
            if let name = region.seam {
                let held = reliefs[host] ?? ([], [])
                let found = held.reliefs.firstIndex { r in
                    guard let id = table(r).values["id"] as? String else { return false }
                    return id == name || id.hasSuffix("/" + name)
                }
                guard let k = found else {
                    throw LivenError("\(t.here("seam")) names `\(name)`, which is no relief's `id` over `\(region.over)`: a seam is an open relief over the region's own mesh")
                }
                guard held.specs[k].open else {
                    throw LivenError("\(t.here("seam")) names `\(name)`, a relief that is not open: a seam is the hole of a relief with `open = true`, whose rim the region carries right up to")
                }
                seam = k
            }
            out[host, default: ([], [])].regions.append(n)
            out[host, default: ([], [])].specs.append(region.spec(region: built, carrier: carrier, seam: seam))
        }
        for host in waiting { out[host] = nil }
        return out
    }

    /// What carries a mesh's regions: the rig's index of its own part, of each carrier in the order its regions'
    /// specs number them, and the inverse of each carrier's world at rest in the mesh's part's space, so a carrier's
    /// world now, read into the mesh's part, times it is the carrier's place from rest.
    struct Carried {
        var part: Int
        var parts: [Int]
        var fromRest: [Transform3]
    }

    /// Each mesh that carries regions, by its shape index, with what carries them: each `carrier` a part of the
    /// member hanging strictly below the mesh's own part, on any branch. Anything else is refused, the region named.
    static func carriedRegions(actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig], table: (Int) -> Table) throws -> [Int: Carried] {
        var out: [Int: Carried] = [:]
        let hosts = Set(places.keys.filter { actors[$0].shape is RegionShape }.compactMap { places[$0]?.root })
        for host in hosts.sorted() {
            guard let place = places[host] else { continue }
            let named = carrierNames(of: host, actors: actors, places: places)
            guard let rig = useRigs[place.use] else {
                let t = table(named[0].region)
                throw LivenError("\(t.here("carrier")): a region is carried by a part of a member in depth, and this member's parts have no joints in depth")
            }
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
            var parts: [Int] = []
            for (n, word) in named {
                let t = table(n)
                guard let j = rig.names.firstIndex(of: word) else {
                    throw LivenError("\(t.here("carrier")) names `\(word)`, which is no part of its member: its parts are \(rig.names.map { "`\($0)`" }.joined(separator: ", "))")
                }
                guard j != place.part else {
                    throw LivenError("\(t.here("carrier")) names `\(word)`, the mesh's own part, which carries the whole mesh: a region is carried by a part below it")
                }
                guard below(j, place.part) else {
                    throw LivenError("\(t.here("carrier")) names `\(word)`, which does not hang below the mesh's own part \(name(place.part)): a region is carried by a part below it")
                }
                if !parts.contains(j) { parts.append(j) }
            }
            out[host] = Carried(part: place.part, parts: parts, fromRest: parts.map { (intoPart * rest[$0]).inverse ?? .identity })
        }
        return out
    }

    /// The bones a lofted mesh is moved by in `pose`: the joints its axis bends through, and the carriers of its
    /// regions, each a part's place now from rest in the mesh's part's space, that part's world now with the mesh's
    /// part's world now undone, times its world at rest undone. Nil for a mesh neither bends nor carries, and where
    /// the pose cannot be read so.
    static func surfaceBones(_ rooted: Rooted, pose: SkeletonPose) -> SurfaceBones? {
        guard rooted.bent != nil || rooted.carried != nil else { return nil }
        guard let fromPart = pose.worlds[rooted.bent?.part ?? rooted.carried!.part].inverse else { return nil }
        func place(_ world: Transform3, _ fromRest: Transform3) -> SurfaceBones.Place {
            let m = (fromPart * world * fromRest).matrix
            func column(_ c: SIMD4<Double>) -> SIMD3<Double> { simd_normalize(SIMD3(c.x, c.y, c.z)) }
            let turn = simd_quatd(simd_double3x3(column(m.columns.0), column(m.columns.1), column(m.columns.2)))
            return SurfaceBones.Place(turn: Turn3(turn.normalized), move: Direction3(m.columns.3.x, m.columns.3.y, m.columns.3.z))
        }
        var before = SurfaceBones.Place.rest, joints: [SurfaceBones.Joint] = [], width = 1.0
        if let bent = rooted.bent {
            joints = zip(bent.parts.indices, bent.parts).map { i, j in
                SurfaceBones.Joint(along: bent.alongs[i], at: bent.fromRest[i].inverse.map { $0.moved(.origin) } ?? .origin, place: place(pose.worlds[j], bent.fromRest[i]))
            }
            before = place(bent.before.map { pose.worlds[$0] } ?? pose.root, bent.beforeFromRest)
            width = bent.blend
        }
        let carriers = rooted.carried.map { carried in zip(carried.parts, carried.fromRest).map { place(pose.worlds[$0], $1) } } ?? []
        return try? SurfaceBones(before: before, joints: joints, width: width, carriers: carriers)
    }
}
