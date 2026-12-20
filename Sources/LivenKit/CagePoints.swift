import Foundation
import LivenEngine
import simd

extension Scene {
    /// What a cage's points read of the rest of its member, resolved once when the movie is read: each point's
    /// `land` as the shape indices of the meshes it names, and each point's written `shares` as the rig's indices of
    /// the parts it names.
    struct CageSources {
        /// The cage's table's path, which a refusal made later names.
        var path: String
        /// Each point's sources, by shape index, in the order its `land` writes them; empty for a point not landed.
        var lands: [[Int]]
        /// Each point's written shares, a part by the rig's index and its share; nil for a point that writes none.
        var written: [[(part: Int, share: Double)]?]
        /// The meshes it shades into across its border, by shape index, in the order its `into` names them; empty
        /// for none (`Scene.cageJoins`).
        var joins: [Int] = []
        /// The `holder/<id>` names its points and its `into` write, in the order written, where its use is held by no
        /// member in depth: each point that names one stands as written and each `into` entry joins nothing.
        var unheld: [String] = []
    }

    /// Each cage, by shape index, with its points' sources and written parts. A `land` entry names a mesh of its own
    /// use by a wrap's rules (`Scene.sourceMesh`); a written share names a part of a member in depth, at most
    /// `CarriedShare.most` other than the mesh's own. Anything else is refused, the point named.
    static func cageSources(actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig], table: (Int) -> Table,
                            leftOut: [String: String]) throws -> [Int: CageSources] {
        var out: [Int: CageSources] = [:]
        let cages = places.keys.sorted().filter { (actors[$0].shape as? MeshShape)?.cage != nil }
        guard !cages.isEmpty else { return out }
        let wraps = Set(places.keys.filter { (actors[$0].shape as? MeshShape)?.wrap != nil })
        let family = wrapFamily(places: places, wraps: wraps)
        for n in cages {
            let caged = (actors[n].shape as! MeshShape).cage!, t = table(n), place = places[n]!
            let path = "\(t.path).cage"
            // With no holder in depth, a point that names a holder's mesh stands where its `at` writes it.
            let held = !holders(of: place.use, useRigs: useRigs).isEmpty
            var unheld: [String] = []
            for name in caged.lands.flatMap({ $0.map(\.mesh) }) + caged.into where !held && name.hasPrefix(holderWord) && !unheld.contains(name) {
                unheld.append(name)
            }
            let lands = try caged.lands.enumerated().map { k, land -> [Int] in
                if !held, land.contains(where: { $0.mesh.hasPrefix(holderWord) }) { return [] }
                return try land.enumerated().map { j, source in
                    try sourceMesh(source.mesh, at: "`\(path).points[\(k)].land[\(j)].mesh`", of: n, as: .point, actors: actors, places: places,
                                   table: table, leftOut: leftOut, family: family, useRigs: useRigs)
                }
            }
            let rig = useRigs[place.use]
            let written = try caged.shares.enumerated().map { k, shares -> [(part: Int, share: Double)]? in
                guard let shares else { return nil }
                let at = "`\(path).points[\(k)].shares`"
                guard let rig else {
                    throw LivenError("\(at): a point goes with a part of a member in depth, and this member's parts have no joints in depth")
                }
                let resolved = try shares.map { s -> (part: Int, share: Double) in
                    guard let j = rig.names.firstIndex(of: s.part) else {
                        throw LivenError("\(at) names `\(s.part)`, which is no part of its member: its parts are \(rig.names.map { "`\($0)`" }.joined(separator: ", "))")
                    }
                    return (j, s.share)
                }
                if resolved.filter({ $0.part != place.part }).count > CarriedShare.most {
                    throw LivenError("\(at) names \(resolved.count) parts: a point goes with at most \(CarriedShare.most) parts besides its mesh's own")
                }
                return resolved
            }
            out[n] = CageSources(path: path, lands: lands, written: written, joins: try cageJoins(n, actors: actors, places: places, useRigs: useRigs, table: table, leftOut: leftOut),
                                 unheld: unheld)
        }
        return out
    }

    /// The meshes cage `n`'s `into` names, by shape index: each a mesh of its own use whose `id` is the name, or,
    /// written `holder/<id>`, of the nearest use that holds it and has one (`Scene.holderMesh`), read as the triangles
    /// it is made of, so a loft, a lock, a shell, a slab, a wrap, a landed or cast mesh of rings in space and another
    /// cage alike. A name that is no mesh of the member, one of another use, the cage itself, a relief or a region (a
    /// part of another mesh's surface, with no triangles of its own) and a mesh a `hide` left out are refused, each
    /// naming the cage's `into` and the name at fault. A `holder/` name in a use held by no member in depth joins nothing.
    static func cageJoins(_ n: Int, actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig], table: (Int) -> Table,
                          leftOut: [String: String]) throws -> [Int] {
        guard let names = (actors[n].shape as? MeshShape)?.cage?.into, !names.isEmpty else { return [] }
        let t = table(n), at = t.here("into"), use = places[n]!.use
        func id(_ m: Int) -> String? { table(m).values["id"] as? String }
        func matches(_ m: Int, _ name: String) -> Bool { id(m).map { $0 == name || $0.hasSuffix("/" + name) } ?? false }
        let held = !holders(of: use, useRigs: useRigs).isEmpty
        return try names.compactMap { name -> Int? in
            let found: Int?
            if name.hasPrefix(holderWord) {
                guard held else { return nil }
                guard let m = try holderMesh(name, at: at, of: n, places: places, useRigs: useRigs, table: table, leftOut: leftOut, art: true,
                                             only: "a cage is shaded only into meshes the movie holds") else {
                    throw LivenError("\(at) names `\(name)`, a mesh of the member that holds this one, and this use is held by no member in depth")
                }
                found = m
            } else {
                found = places.keys.sorted().first(where: { places[$0]?.use == use && matches($0, name) })
            }
            guard let m = found else {
                let scope = id(n).flatMap { own in own.lastIndex(of: "/").map { String(own[..<$0]) } }
                if let why = scope.flatMap({ leftOut["\($0)/\(name)"] }) ?? leftOut[name] {
                    throw LivenError("\(at) names `\(name)`, which is left out of the movie (\(why)): a cage is shaded only into meshes the movie holds")
                }
                if places.keys.contains(where: { places[$0]?.use != use && matches($0, name) }) {
                    let hint = holderFind(name, above: use, places: places, useRigs: useRigs, table: table, art: true) != nil
                        ? "; name its holder's as `\(holderWord)\(name)`" : ""
                    throw LivenError("\(at) names `\(name)`, a mesh of another use: a cage is shaded only into the meshes of its own member\(hint)")
                }
                throw LivenError("\(at) names `\(name)`, which is no mesh's `id` in this member")
            }
            if actors[m].shape is ReliefShape || actors[m].shape is RegionShape {
                let host = places[m]?.root.flatMap(id).map { "`\($0)`" } ?? "the mesh it lies on"
                throw LivenError("\(at) names `\(name)`, a \(actors[m].shape is ReliefShape ? "relief" : "region"), part of another mesh's surface with no triangles of its own: name its host, \(host)")
            }
            guard actors[m].shape is MeshShape else {
                throw LivenError("\(at) names `\(name)`, a `\(actors[m].kind)`: a cage is shaded into meshes")
            }
            if m == n { throw LivenError("\(at) names `\(name)`, the cage itself: a cage is shaded into other meshes") }
            return m
        }
    }

    /// How far, px, a landed point's clearance off a source may stand past its least and still count it a mesh the
    /// point landed on, so a point set down in the crease of two meshes goes with both.
    static let cageCrease = 0.5

    /// A cage's control points as they rest, in its part's space, with what carries them.
    struct CagePoints {
        /// Each point where it stands: as written, or where its `land` set it down.
        var points: [SIMD3<Double>]
        /// Each point's shares of the carriers, beside `points`; nil where no point goes with any part but the mesh's own.
        var shares: [CarriedShare]?
        /// The parts that carry its points, each by its place in `CarriedShare.index`; nil where none does.
        var carried: Carried?
    }

    /// Cage `n`'s points as they rest, once the meshes they land on are made: the points that write the same `land`
    /// set down together on those meshes as they rest by the engine's `Landing` (kept by `SurfaceCache` for every load
    /// whose numbers are the same), and each point's shares of its member's parts. A point's written shares win; a
    /// landed point goes with the part of each mesh it stands its depth off, shared evenly where it stands in the
    /// crease of meshes of two or more parts; any other point goes with the mesh's own part alone. Nil while a mesh a
    /// point lands on waits to be made.
    static func cagePoints(_ n: Int, sources: CageSources, actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig],
                           out: [Int: Rooted]) throws -> CagePoints? {
        guard let caged = (actors[n].shape as? MeshShape)?.cage, let place = places[n] else { return nil }
        var points = caged.cage.points.map(\.vector)
        // The parts each landed point stands on, by the rig's index; empty for a point not landed.
        var landedOn = [[Int]](repeating: [], count: points.count)
        struct Key: Hashable { let mesh: Int, depth: Double }
        var groups: [[Key]: [Int]] = [:], order: [[Key]] = []
        for k in points.indices where !sources.lands[k].isEmpty {
            let key = zip(sources.lands[k], caged.lands[k]).map { Key(mesh: $0, depth: $1.depth) }
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(k)
        }
        for key in order {
            let members = groups[key]!
            guard let placed = wrapPlaced(n, sources: key.map(\.mesh), depths: key.map(\.depth), actors: actors, places: places, useRigs: useRigs,
                                          out: out) else { return nil }
            let row = members.map { points[$0] }
            let set: [SIMD3<Double>]
            do {
                set = try SurfaceCache.shared.landing(for: LandingKey(points: row, sources: placed)) { placed }
            } catch let refusal as Landing.Refusal {
                let k = members[refusal.point], land = caged.lands[k]
                let a = land[refusal.first].mesh, b = land[refusal.second].mesh
                throw LivenError("`\(sources.path).points[\(k)]` stands in the crease of `\(a)` and `\(b)`, \(CastMembers.written((refusal.inside * 1000).rounded() / 1000)) px inside `\(b)`'s cover: move the point or land it on one of them")
            } catch {
                throw LivenError("`\(sources.path).points[\(members[0])].land`: \(error)")
            }
            for (i, k) in members.enumerated() { points[k] = set[i] }
            // A mesh of another use, one that holds the cage's, is no part of the cage's rig: a point landed on it
            // goes with the cage's own part.
            let parts = key.map { places[$0.mesh].flatMap { $0.use == place.use ? $0.part : nil } ?? place.part }
            if Set(parts).count == 1 {
                for k in members { landedOn[k] = [parts[0]] }
                continue
            }
            // Meshes of two or more parts: each point goes with the parts of the meshes it stands its depth off.
            let rays = placed.map { source in
                MeshRays(triangles: stride(from: 0, to: source.indices.count, by: 3).map { i in
                    (source.positions[Int(source.indices[i])], source.positions[Int(source.indices[i + 1])], source.positions[Int(source.indices[i + 2])])
                })
            }
            for k in members {
                let gaps = zip(rays, key).map { rays, s in (rays.nearest(to: points[k])?.distance ?? .infinity) - s.depth }
                let least = gaps.min() ?? 0
                var on: [Int] = []
                for (j, gap) in gaps.enumerated() where gap <= least + cageCrease && !on.contains(parts[j]) { on.append(parts[j]) }
                landedOn[k] = on
            }
        }
        guard let rig = useRigs[place.use] else { return CagePoints(points: points, shares: nil, carried: nil) }
        // Each point's shares of the parts other than the mesh's own, by the rig's index.
        let each: [[(part: Int, share: Double)]] = points.indices.map { k in
            if let written = sources.written[k] { return written.filter { $0.part != place.part } }
            let on = landedOn[k]
            guard !on.isEmpty else { return [] }
            return on.filter { $0 != place.part }.prefix(CarriedShare.most).map { ($0, 1 / Double(on.count)) }
        }
        var parts: [Int] = []
        for shares in each { for s in shares where !parts.contains(s.part) { parts.append(s.part) } }
        guard !parts.isEmpty else { return CagePoints(points: points, shares: nil, carried: nil) }
        guard parts.count <= SurfaceBones.mostCarriers else {
            throw LivenError("`\(sources.path)`: its points go with \(parts.count) parts, and a mesh's points go with at most \(SurfaceBones.mostCarriers)")
        }
        let shares = each.map { list -> CarriedShare in
            var share = SIMD4<Float>.zero, index = SIMD4<UInt8>.zero
            for (slot, s) in list.enumerated() {
                share[slot] = Float(s.share)
                index[slot] = UInt8(parts.firstIndex(of: s.part)!)
            }
            return CarriedShare(share: share, index: index)
        }
        let rest = rig.skeleton.worlds(root: .identity, turns: [])
        let intoPart = rest[place.part].inverse ?? .identity
        let carried = Carried(part: place.part, parts: parts, fromRest: parts.map { (intoPart * rest[$0]).inverse ?? .identity })
        return CagePoints(points: points, shares: shares, carried: carried)
    }
}
