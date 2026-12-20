import Foundation
import LivenEngine
import simd

extension MeshShape {
    /// A mesh lofted from rings that takes its rings from a wrap of other meshes of its member: each source grown by
    /// its depth square to its surface, the outermost surface found along each ring's rays and hollows narrower than
    /// `bridge` spanned. The scene works its rings out once its sources are lofted (`Scene.rootedMeshes`); until then
    /// its `spec` holds the axis, front, around, steps, hollow and cuts with two placeholder stations.
    struct Wrapping {
        struct Source: Equatable {
            let mesh: String
            let depth: Double
        }
        let sources: [Source]
        let bridge: Double
        let stations: Int
        let spec: LoftSpec

        static let stationsRange = 4 ... 128
        static let aroundRange = 8 ... 256
        static let defaultStations = 32
        static let defaultAround = 128
        static let defaultSteps = 2

        /// The two stations a wrap's spec stands on until its rings are worked out.
        static let placeholder = [LoftSpec.Station(at: 0, ring: .ellipse(w: 1, d: 1)),
                                  LoftSpec.Station(at: 1, ring: .ellipse(w: 1, d: 1))]

        /// The keys a wrap writes in place of `rings`: its sources, its bridge and its count of stations.
        struct Written {
            let sources: [Source]
            let bridge: Double
            let stations: Int
        }

        /// Reads `wrap`, `bridge` and `stations`, refusing what a wrap does not take.
        static func read(_ t: Table) throws -> Written {
            let raw: [Any]
            if let list = t.values["wrap"] as? [Any] { raw = list } else if let one = t.values["wrap"] as? [String: Any] { raw = [one] } else {
                throw LivenError("\(t.here("wrap")) is a list of the meshes this one wraps, each `{ mesh = \"<id>\", depth = <px> }`")
            }
            guard !raw.isEmpty else {
                throw LivenError("\(t.here("wrap")) names no mesh: give one or more `{ mesh = \"<id>\", depth = <px> }`")
            }
            let sources = try raw.enumerated().map { k, v -> Source in
                let path = "\(t.path).wrap[\(k)]"
                guard let values = v as? [String: Any] else {
                    throw LivenError("`\(path)` is a mesh this one wraps, `{ mesh = \"<id>\", depth = <px> }`")
                }
                let e = Table(values, path: path)
                try e.only(["mesh", "depth"])
                let mesh = try e.require("mesh", try e.string("mesh"))
                let depth = try e.require("depth", try e.number("depth"))
                guard depth >= 0, depth.isFinite else {
                    throw LivenError("\(e.here("depth")) is how far, px, the skin stands off `\(mesh)` square to its surface, 0 or more")
                }
                return Source(mesh: mesh, depth: depth)
            }
            let bridge = try t.number("bridge") ?? 0
            guard bridge >= 0, bridge.isFinite else {
                throw LivenError("\(t.here("bridge")) is the radius, px, of the ball rolled over what it wraps to span its hollows, 0 or more")
            }
            var stations = defaultStations
            if let d = try t.number("stations") {
                guard d == d.rounded(), stationsRange.contains(Int(exactly: d) ?? 0) else {
                    throw LivenError("\(t.here("stations")) is how many rings a wrap stands along its axis, a whole number from \(stationsRange.lowerBound) to \(stationsRange.upperBound)")
                }
                stations = Int(d)
            }
            return Written(sources: sources, bridge: bridge, stations: stations)
        }
    }

    /// The keys a wrapped mesh may not write beside `wrap`: a wrap is lofted from no rings, grows from no host, is
    /// shaded into none, does not bend and is not extruded.
    static let wrapRefused = ["rings", "over", "address", "meld", "into", "blend", "d", "thick", "rule"]

    /// Refuses, when the shape is read, what a wrapped mesh does not take, and a wrap's keys on a mesh with no `wrap`.
    static func checkWrap(_ t: Table) throws {
        guard t.has("wrap") else {
            for key in ["bridge", "stations"] where t.has(key) && !(t.has("surface") && (key == "stations" || t.has("cast"))) {
                throw LivenError("\(t.here(key)): `\(key)` goes with `wrap`, the meshes a mesh wraps, and this mesh wraps none")
            }
            return
        }
        for key in wrapRefused where t.has(key) {
            throw LivenError("\(t.here(key)): a mesh that wraps others takes its rings from them, so it takes no `\(key)`")
        }
        if let axis = t.values["axis"] as? [Any], let k = axis.firstIndex(where: { $0 is String }) {
            throw LivenError("`\(t.path).axis[\(k)]`: a mesh that wraps others does not bend through parts, so its axis is points of three numbers, `[x, y, z]`, in its part's space")
        }
    }
}

extension Scene {
    /// Each mesh that wraps others, by shape index, with the meshes it wraps in the order written: each the mesh of
    /// its own use whose `id` its entry names. A name that is no mesh of the use, the wrap itself, another wrap or
    /// anything grown from one, a relief or a region, and a mesh a `hide` left out are refused, each naming the wrap's
    /// entry and the name at fault.
    static func wrapSources(actors: [Actor], places: [Int: FormPlace], table: (Int) -> Table, leftOut: [String: String]) throws -> [Int: [Int]] {
        var out: [Int: [Int]] = [:]
        let wraps = places.keys.sorted().filter { (actors[$0].shape as? MeshShape)?.wrap != nil }
        guard !wraps.isEmpty else { return out }
        let family = wrapFamily(places: places, wraps: Set(wraps))
        for n in wraps {
            let wrap = (actors[n].shape as! MeshShape).wrap!, t = table(n)
            out[n] = try wrap.sources.enumerated().map { k, source -> Int in
                try sourceMesh(source.mesh, at: "`\(t.path).wrap[\(k)].mesh`", of: n, as: .wrapped, actors: actors, places: places, table: table,
                               leftOut: leftOut, family: family)
            }
        }
        return out
    }

    /// What names a source mesh: a wrap, a `land` entry or a `cast`, each with its own words for a refusal.
    enum SourceUse {
        case wrapped, landed, cast, point

        var only: String {
            switch self {
            case .wrapped: return "a wrap reads only meshes the movie holds"
            case .landed: return "a ring is landed only on meshes the movie holds"
            case .cast: return "a mesh is cast only onto meshes the movie holds"
            case .point: return "a cage's point is landed only on meshes the movie holds"
            }
        }
        var done: String {
            switch self {
            case .wrapped: return "wrapped"
            case .landed, .point: return "landed on"
            case .cast: return "cast onto"
            }
        }
        var takes: String {
            switch self {
            case .wrapped: return "a wrap wraps meshes"
            case .landed: return "a ring is landed on meshes"
            case .cast: return "a mesh is cast onto meshes"
            case .point: return "a cage's point is landed on meshes"
            }
        }
        /// What a source names when it names the mesh that reads it.
        var other: String {
            switch self {
            case .wrapped: return "a wrap wraps other meshes"
            case .landed: return "a ring is landed on other meshes"
            case .cast: return "a mesh is cast onto other meshes"
            case .point: return "a cage's point is landed on other meshes"
            }
        }
        /// What a source names when it names a mesh of the member that holds its own, which only a cage's point reads.
        var ownOnly: String {
            switch self {
            case .wrapped: return "a wrap wraps only the meshes of its own member"
            case .landed: return "a ring is landed only on the meshes of its own member"
            case .cast: return "a mesh is cast only onto the meshes of its own member"
            case .point: return "a cage's point is landed on the meshes of its own member or, as `holder/<id>`, of one that holds it"
            }
        }
    }

    /// The mesh of `n`'s own use whose `id` is `name`, as a source a wrap wraps, a ring is landed on or a sheet
    /// is cast onto (`how`): a loft, a shell, a slab or a cage made before the wraps. A name that is no mesh of the use, the mesh
    /// itself, a wrap or anything grown from one (`family`), a mesh of rings in space or anything grown from one, a
    /// relief or a region, a cage named by another cage's point, and a mesh a `hide` left out are refused, each naming
    /// `at`, the entry, and the name at fault.
    static func sourceMesh(_ name: String, at: String, of n: Int, as how: SourceUse, actors: [Actor], places: [Int: FormPlace], table: (Int) -> Table,
                           leftOut: [String: String], family: Set<Int>, useRigs: [Int: UseRig] = [:]) throws -> Int {
        let lands = how != .wrapped
        func shown(_ n: Int) -> String { (table(n).values["id"] as? String).map { "`\($0)`" } ?? "`\(table(n).path)`" }
        func id(_ n: Int) -> String? { table(n).values["id"] as? String }
        let use = places[n]!.use
        let found: Int?
        if name.hasPrefix(holderWord) {
            // A cage's point names a mesh of a member that holds its own; nothing else reads one.
            guard how == .point else { throw LivenError("\(at) names `\(name)`, a mesh of the member that holds this one: \(how.ownOnly)") }
            guard let m = try holderMesh(name, at: at, of: n, places: places, useRigs: useRigs, table: table, leftOut: leftOut, art: false,
                                         only: how.only) else {
                throw LivenError("\(at) names `\(name)`, a mesh of the member that holds this one, and this use is held by no member in depth")
            }
            found = m
        } else {
            found = places.keys.sorted().first { m in
                guard places[m]?.over == nil, places[m]?.use == use, let mine = id(m) else { return false }
                return mine == name || mine.hasSuffix("/" + name)
            }
        }
        guard let m = found else {
            // A mesh a `hide` left out is named in the use's own scope.
            let scope = id(n).flatMap { own in own.lastIndex(of: "/").map { String(own[..<$0]) } }
            if let why = scope.flatMap({ leftOut["\($0)/\(name)"] }) ?? leftOut[name] {
                throw LivenError("\(at) names `\(name)`, which is left out of the movie (\(why)): \(how.only)")
            }
            if how == .point, holderFind(name, above: use, places: places, useRigs: useRigs, table: table, art: false) != nil {
                throw LivenError("\(at) names `\(name)`, which is no mesh's `id` in this member; name its holder's as `\(holderWord)\(name)`")
            }
            throw LivenError("\(at) names `\(name)`, which is no mesh's `id` in this member")
        }
        if actors[m].shape is ReliefShape || actors[m].shape is RegionShape {
            let host = places[m]?.root.map(shown) ?? "the mesh it lies on"
            throw LivenError("\(at) names `\(name)`, a \(actors[m].shape is ReliefShape ? "relief" : "region"), part of another mesh's surface: name its host, \(host), which is \(how.done) with it")
        }
        guard actors[m].shape is MeshShape else {
            throw LivenError("\(at) names `\(name)`, a `\(actors[m].kind)`: \(how.takes)")
        }
        if how == .point, m != n, (actors[m].shape as? MeshShape)?.cage != nil {
            throw LivenError("\(at) names `\(name)`, a cage: \(how.takes) lofted, wrapped or extruded, and a cage's point is landed on no other cage")
        }
        if lands, m == n {
            throw LivenError("\(at) names `\(name)`, the mesh itself: \(how.other)")
        }
        if family.contains(m) {
            var chain = [m], up = places[m]?.root
            while let h = up, !chain.contains(h), chain.count <= rootChain + 1 { chain.append(h); up = places[h]?.root }
            let what = m == n ? "the wrap itself" : chain.count == 1 ? "a mesh that wraps others" : "grown from a mesh that wraps others, \(chain.map(shown).joined(separator: " → "))"
            let made = how == .wrapped ? "a wrap is made from meshes that are made before it" : how.takes + " that are made before the wraps"
            throw LivenError("\(at) names `\(name)`, \(what): \(made), and no mesh that wraps others is")
        }
        var up: Int? = m, steps = 0
        while let h = up, steps <= rootChain + 1 {
            // A mesh of rings in space that lands a ring or is cast is made in the second pass, beside the wraps, so
            // nothing made there reads it. One that does neither is lofted when it is read, as a mesh of rings is.
            if let free = (actors[h].shape as? MeshShape)?.free, free.waits {
                throw LivenError("\(at) names `\(name)`: a mesh of rings in space that lands a ring or is cast is made after the meshes it is landed on or cast onto, so nothing else is made from it")
            }
            up = places[h]?.root
            steps += 1
        }
        return m
    }

    /// The meshes made after the wraps: each wrap and everything whose root chain reaches one, its reliefs, regions,
    /// shells and locks among them.
    static func wrapFamily(places: [Int: FormPlace], wraps: Set<Int>) -> Set<Int> {
        guard !wraps.isEmpty else { return [] }
        return Set(places.keys.filter { n in
            var at: Int? = n, steps = 0
            while let h = at, steps <= rootChain + 1 {
                if wraps.contains(h) { return true }
                at = places[h]?.root
                steps += 1
            }
            return false
        })
    }

    /// Wrap `n` lofted from its sources as they rest: each source's surface sampled within `Wrap.tolerance`, placed in
    /// the wrap's part space by the member's skeleton at rest, its rings worked out (kept by `SurfaceCache` for every
    /// load whose numbers are the same) and the wrap lofted through them. Nil while a source waits to be made, a shell
    /// built by `op` and what grows from it, which the scene makes once it can pose their art.
    static func wrapped(_ n: Int, sources: [Int], actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig], out: [Int: Rooted],
                        carried: Carried?, table: (Int) -> Table) throws -> Rooted? {
        guard let wrap = (actors[n].shape as? MeshShape)?.wrap,
              let placed = wrapPlaced(n, sources: sources, depths: wrap.sources.map(\.depth), actors: actors, places: places, useRigs: useRigs, out: out) else { return nil }
        let t = table(n)
        let key = WrapKey(axis: wrap.spec.axis, front: wrap.spec.front, stations: wrap.stations, around: wrap.spec.around,
                          bridge: wrap.bridge, sources: placed)
        var spec = wrap.spec
        do {
            spec.stations = try SurfaceCache.shared.wrap(for: key) { placed }.stations
            let (loft, mesh) = try SurfaceCache.shared.mesh(for: spec)
            return Rooted(loft: loft, mesh: mesh, carried: carried)
        } catch {
            throw LivenError("\(t.here("wrap")): \(error)")
        }
    }

    /// The `sources` of mesh `n`, a wrap or a mesh that lands a ring, as it reads them: each surface sampled within
    /// `Wrap.tolerance` and placed in `n`'s part space by the member's skeleton at rest, with its depth of `depths`.
    /// Nil while a source waits to be made.
    static func wrapPlaced(_ n: Int, sources: [Int], depths: [Double], actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig],
                           out: [Int: Rooted]) -> [WrapSource]? {
        guard depths.count == sources.count else { return nil }
        var placed: [WrapSource] = []
        for (k, m) in sources.enumerated() {
            guard let read = restPlaced(m, into: n, actors: actors, places: places, useRigs: useRigs, out: out) else { return nil }
            placed.append(WrapSource(mesh: read.mesh, place: read.place, depth: depths[k], loft: read.loft))
        }
        return placed
    }

    /// Mesh `m` as made, sampled within `Wrap.tolerance`, with the place that sets it down in mesh `n`'s part space
    /// by the member's skeleton at rest, every turn none, and the loft behind its triangles where it has one: how a
    /// wrap, a landing, a cast and a cage's join read another mesh of the member. Nil while `m` waits to be made.
    static func restPlaced(_ m: Int, into n: Int, actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig],
                           out: [Int: Rooted]) -> (mesh: SurfaceMesh, place: simd_double4x4, loft: Loft?)? {
        guard let place = places[n] else { return nil }
        guard let mesh = actors[m].shape as? MeshShape, let at = places[m] else { return nil }
        guard let between = restBetween(at, into: place, useRigs: useRigs) else { return nil }
        let surface: SurfaceMesh
        // The loft behind the triangles, which the wrap reads a lofted source by.
        var behind: Loft?
        var slab = Transform3.identity
        if let made = out[m] {
            if mesh.shell != nil {
                surface = made.mesh
            } else {
                let read = sampled(made, tolerance: Wrap.tolerance)
                (surface, behind) = (read.mesh, read.loft)
            }
        } else if mesh.shell != nil || at.root != nil {
            return nil
        } else if let loft = mesh.loft {
            let read = sampled(Rooted(loft: loft, mesh: mesh.mesh), tolerance: Wrap.tolerance)
            (surface, behind) = (read.mesh, read.loft)
        } else if mesh.thick != nil {
            surface = mesh.mesh
            slab = mesh.place ?? .identity
        } else {
            return nil
        }
        // A loft's smooth surface is read through a place that keeps its normals' directions, and not through a held
        // use scaled differently across and down, which is read by its triangles.
        return (surface, (between.place * slab).matrix, between.uniform ? behind : nil)
    }
}
