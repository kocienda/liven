import CoreGraphics
import Foundation
import LivenEngine
import simd

/// A relief: part of a lofted mesh's own surface stood out or sunk in, written as a shell is, by `over`, the `id` of
/// the mesh it shapes in its own part, an `address` on that mesh, and its region, a path `d` flat about the address
/// as art is (x px around, y px down the axis), written `through` points or the outline of the art `of` names, or
/// built by `op` from the outlines of several, or, with `width`, the open line `d` or `through` with everything within
/// half that width of it (`WrittenRegion`). Its `rise` is px out from the surface,
/// or in where it is negative; its edge comes to the surface as a `wall`, a `round` or, unless written, a `taper` over
/// its `lip` (a round edge's foot stands upright, which no grid holds), and a `swell` stands it higher or lower about
/// a place. A relief draws nothing of its own and takes no paint: it is
/// gathered onto its host's loft before the host is lofted (`Scene.rootedMeshes`), so the host's surface is the
/// relief, and art, shells and meshes grown on the host follow it.
struct ReliefShape: Form {
    /// None: a relief is painted as the surface of the mesh it shapes.
    let paint: Paint
    let over: String
    let address: SurfaceAddress
    /// The region or the line as written in `d` or `through`; for a region built from art, empty until the scene
    /// builds it.
    let path: CGPath
    let evenOdd: Bool
    /// For a line, its width; nil for a region.
    let width: Double?
    let rise: Double
    let edge: ShellSpec.Edge
    let lip: Double?
    let swells: [ShellSpec.Swell]
    /// Whether the host is left out past the relief's edge, a hole through it (`open = true`).
    let open: Bool
    /// For an open relief, how thick its host reads at the hole's rim, px (`rim`).
    let rim: Double
    let op: PathShape.Op?
    let of: [String]

    /// How near a flattened curve of a relief's region stands to the curve, px: the written surface's, and the
    /// coarsest a surface sized for the picture takes (`Scene.sampled`).
    static let tolerance = 0.05

    /// The share of a sized host's drawn tolerance a relief's region is flattened within, never coarser than
    /// `tolerance`. The fall's height is the region's distance to its flattened outline, so inside a bend its slope
    /// turns at each of the outline's vertices; flattened within a fixed 0.05 px those turns show as bumps along a tone's
    /// edge on a surface drawn large, and flattened within this share of the quarter px the surface is laid within they
    /// do not.
    static let flattening = 16.0

    /// The relief's spec on its host, its region `region` where the scene built one by `op`.
    func spec(region: CGPath? = nil) -> ReliefSpec {
        let shape = region ?? path
        let written: ReliefSpec.Region = width.map { ReliefSpec.line(shape, width: $0) } ?? ReliefSpec.area(shape, evenOdd: evenOdd)
        var spec = ReliefSpec(address: address, region: written, rise: rise, edge: edge, lip: lip, swells: swells, tolerance: Self.tolerance, open: open)
        spec.thick = rim
        return spec
    }

    init(_ t: Table, _ env: Env) throws {
        paint = try Paint(Table([:], path: t.path), env, color: nil)
        if t.has("of"), t.has("width") {
            throw LivenError("\(t.here("width")): a region built from art is filled as its art is, and takes no `width`")
        }
        if let w = try t.number("width") {
            guard w > 0, w.isFinite else { throw LivenError("\(t.here("width")) is how wide the ridge or furrow along the line is, px, more than 0") }
            if t.has("rule") { throw LivenError("\(t.here("rule")): a relief along a line by `width` fills no region, and takes no `rule`") }
            width = w
        } else {
            width = nil
        }
        let region = try WrittenRegion.read(t, what: "relief", line: width != nil)
        op = region.op
        of = region.of
        path = region.path
        evenOdd = region.evenOdd
        over = try t.require("over", try t.string("over"))
        guard t.has("address") else {
            throw LivenError("`\(t.path)` shapes the mesh `over` names: give it `address = [along, around]`, the share of that mesh's axis from 0 to 1 and degrees from its front")
        }
        guard let a = try? t.numbers("address", count: [2]), a.allSatisfy(\.isFinite), (0...1).contains(a[0]) else {
            throw LivenError("\(t.here("address")) is `[along, around]`: the share of the host's axis from 0 to 1, and degrees from its front")
        }
        let turned = a[1].truncatingRemainder(dividingBy: 360)
        address = SurfaceAddress(a[0], turned < 0 ? turned + 360 : turned)
        guard let rise = try t.number("rise") else {
            throw LivenError("`\(t.path)` is a relief: give it `rise`, how far it stands out from the mesh it shapes, px, or in where it is less than 0")
        }
        guard rise != 0, rise.isFinite else { throw LivenError("\(t.here("rise")) is how far the relief stands out, px, or in where it is less than 0; not 0") }
        self.rise = rise
        let word = try t.string("edge") ?? ShellSpec.Edge.taper.rawValue
        guard let edge = ShellSpec.Edge(rawValue: word) else {
            throw LivenError("\(t.here("edge")) is how the relief's edge comes to the surface, wall, round or taper, not `\(word)`")
        }
        self.edge = edge
        lip = try t.number("lip")
        if let lip {
            if edge == .wall {
                throw LivenError("\(t.here("lip")): `lip` is the width a `round` or a `taper` comes over, and a `wall` comes straight")
            }
            guard lip > 0, lip.isFinite else { throw LivenError("\(t.here("lip")) is the width from its edge the relief comes to the surface over, px, more than 0") }
        }
        swells = try MeshShape.readSwells(t, of: "relief")
        open = try t.bool("open")
        rim = try t.number("rim") ?? 0
        guard rim >= 0, rim.isFinite else { throw LivenError("\(t.here("rim")) is how thick the mesh reads at the hole's rim, px, 0 or more") }
    }
}

extension Scene {
    /// The keys of a shape a relief takes besides its own: it stands where its host's surface is, so nothing places
    /// it, paints it or moves it.
    static let reliefShapeKeys: Set<String> = ["kind", "like", "id", "in", "hide", "lock", "each", "over", "address", "frame"]

    /// Refuses, when the shape is read, what a relief does not take.
    static func checkRelief(_ t: Table) throws {
        for key in shapeKeys where t.has(key) && !reliefShapeKeys.contains(key) {
            throw LivenError("\(t.here(key)): a relief is part of the surface of the mesh `over` names, and takes no `\(key)`")
        }
    }

    /// Each host's reliefs' specs, by the host's shape index, in the order they are written; a host with a relief
    /// whose region is built from art and not yet in `regions` is left out, and lofted as it is until it is.
    static func reliefSpecs(actors: [Actor], places: [Int: FormPlace], regions: [Int: CGPath]) -> [Int: (reliefs: [Int], specs: [ReliefSpec])] {
        var out: [Int: (reliefs: [Int], specs: [ReliefSpec])] = [:]
        var waiting: Set<Int> = []
        for n in places.keys.sorted() {
            guard let relief = actors[n].shape as? ReliefShape, let host = places[n]?.root else { continue }
            var region: CGPath?
            if !relief.of.isEmpty {
                guard let built = regions[n] else {
                    waiting.insert(host)
                    continue
                }
                region = built
            }
            out[host, default: ([], [])].reliefs.append(n)
            out[host, default: ([], [])].specs.append(relief.spec(region: region))
        }
        for host in waiting { out[host] = nil }
        return out
    }

    /// `base`, a host as lofted, lofted again with its reliefs and its carried regions, carried by `carried`: each
    /// measured alone first on the host as it is, so one that cannot stand on it is refused by its own name.
    static func relieved(_ base: Rooted, reliefs: [Int], specs: [ReliefSpec], regions: [Int] = [], carriedSpecs: [CarriedRegionSpec] = [],
                         carried: Carried? = nil, table: (Int) -> Table) throws -> Rooted {
        // A cage has no loft and takes no relief or region, which are refused when it is read.
        guard let host = base.loft else { return base }
        for (n, spec) in zip(reliefs, specs) {
            do {
                _ = try SurfaceHeight(relief: spec, on: host)
            } catch {
                let t = table(n)
                throw LivenError("\(t.here(WrittenRegion.key(t))): \(error)")
            }
        }
        for (n, spec) in zip(regions, carriedSpecs) {
            do {
                let seam = try spec.seam.map { try SurfaceHeight(relief: specs[$0], on: host) }
                _ = try SurfaceHeight(carried: spec, on: host, seam: seam)
            } catch {
                let t = table(n)
                throw LivenError("\(t.here(WrittenRegion.key(t))): \(error)")
            }
        }
        var spec = host.spec
        spec.reliefs = specs
        spec.carried = carriedSpecs
        let (loft, surface): (Loft, SurfaceMesh)
        do {
            (loft, surface) = try SurfaceCache.shared.mesh(for: spec)
        } catch {
            throw LivenError("\(table(reliefs.first ?? regions[0]).here("over")): with its \(reliefs.isEmpty ? "regions" : "reliefs"), \(error)")
        }
        var made = Rooted(loft: loft, mesh: surface, bent: base.bent, carried: carried ?? base.carried)
        if made.bent != nil { (made.bent!.spine, made.bent!.reach) = Bent.spine(of: loft, mesh: surface) }
        return made
    }
}

extension Scene {
    // MARK: A relief's rise in each frame

    /// Each host one of whose reliefs a `frame.rise` moves, with every relief it has in the order its loft's spec
    /// holds them (`reliefSpecs`). A host none of whose reliefs moves is left out, and is drawn as it was lofted.
    static func risingReliefs(actors: [Actor], places: [Int: FormPlace], regions: [Int: CGPath] = [:]) -> [Int: [Int]] {
        reliefSpecs(actors: actors, places: places, regions: regions).compactMapValues { entry in
            entry.reliefs.contains { actors[$0].frame["rise"] != nil } ? entry.reliefs : nil
        }
    }

    /// The hosts' surfaces as their reliefs stood last, at each step: a host is drawn and the art over it lifted from
    /// one surface in a frame, and a relief that has stopped asks for the same one again.
    final class RisenKeep {
        private struct Key: Hashable {
            var host: Int
            var step: Int
        }

        private let lock = NSLock()
        private var kept: [Key: (rises: [Double], made: Rooted)] = [:]

        func answer(_ host: Int, step: Int, rises: [Double], _ make: () -> Rooted) -> Rooted {
            let key = Key(host: host, step: step)
            lock.lock()
            if let known = kept[key], known.rises == rises {
                lock.unlock()
                return known.made
            }
            lock.unlock()
            let made = make()
            lock.lock()
            defer { lock.unlock() }
            kept[key] = (rises, made)
            return made
        }
    }

    /// Mesh `n` sampled for `step` as it stands at `t`: `sized`'s surface, and for a host one of whose reliefs a
    /// `frame.rise` moves, that surface with each relief at its rise in the frame, the vertices a moved relief reaches
    /// stood again and nothing else made (`Loft.risen`). A relief whose formula gives nothing stands at its written
    /// rise. What grows from the host or lies on it as a shell was made on its written surface and stays there.
    func risenSized(_ n: Int, step: Int, at t: Double) -> Rooted? {
        guard let base = sized(n, step: step) else { return nil }
        guard let reliefs = risingHosts[n], base.shell == nil else { return base }
        let written = reliefs.map { (actors[$0].shape as? ReliefShape)?.rise ?? 0 }
        let rises = zip(reliefs, written).map { r, rise -> Double in
            guard actors[r].frame["rise"] != nil, let (p, _) = pose(actors[r], t), case .number(let d)? = p.framed[slot: FrameSlot.rise] else { return rise }
            return d
        }
        return risenKept.answer(n, step: step, rises: rises) {
            guard let (loft, mesh) = base.loft?.risen(rises, mesh: base.mesh) else { return base }
            var made = Rooted(loft: loft, mesh: mesh, bent: base.bent, carried: base.carried)
            // A bent host's box is its spine grown by how far its surface stands from it, which a rise moves.
            made.bent?.reach += zip(rises, written).reduce(0) { max($0, abs($1.0 - $1.1)) }
            return made
        }
    }

    /// The moment past which every relief a `frame.rise` moves on host `n` stands still, `-∞` for a host with none:
    /// till then its surface, and the art over it, are made for each frame and kept by nothing.
    func riseSettle(of n: Int) -> Double {
        guard let reliefs = risingHosts[n] else { return -.infinity }
        guard let rest = restPoses else { return .infinity }
        return reliefs.reduce(-.infinity) { max($0, rest.shapeFrame[$1]) }
    }
}
