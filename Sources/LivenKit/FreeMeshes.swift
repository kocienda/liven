import Foundation
import LivenEngine
import simd

extension MeshShape {
    /// A mesh written as a surface of rings in space: `surface` names a Bingo `fn` of `(round, along)`, each a share
    /// from 0 to 1, that gives a point in depth in the mesh's part's space, worked out once when its member is read
    /// at `around` places round each of `stations` rings (`BingoValues.surfaceGrid`). Its rings stand where the
    /// function gives them, on no axis, and both its ends are open.
    struct FreeSurface {
        /// The spec it is lofted by: its grid, the columns and steps it is drawn by, its rim and its hollow.
        let spec: LoftSpec
        /// Its `land` entries, each an end ring set down on other meshes, which the scene makes once those are made.
        let landings: [Land]
        /// Its `cast`, the meshes its whole grid is set down on and how, which the scene makes once those are made.
        var cast: Cast? = nil
        /// Whether it writes `land`.
        var lands: Bool { !landings.isEmpty }
        /// Whether the scene makes it, after the meshes it names: it writes `land` or `cast`.
        var waits: Bool { lands || cast != nil }

        /// A mesh's `cast`: the meshes its sheet is set down on with the depth it stands off each, and the cast's
        /// measures, how far behind each point its ray starts, its bridge, its span and its offsets.
        struct Cast: Equatable {
            let sources: [Wrapping.Source]
            let measures: SheetCast.Measures
        }

        /// One entry of `land`: an end ring, the meshes it is set down on with the depth it stands off each, and
        /// the share of the surface from that ring over which its move dies away.
        struct Land: Equatable {
            let last: Bool
            let sources: [Wrapping.Source]
            let reach: Double

            var ring: String { last ? "last" : "first" }
        }
    }

    /// The build key a free mesh's grid is written at when its member is read, which no file writes.
    static let gridKey = "surface-grid"
    /// The build key a cast sheet's offsets are written at when its member is read, which no file writes.
    static let castOffsetsKey = "cast-offset-grid"
    /// The keys that go with `cast` and with nothing else.
    static let castKeys = ["behind", "cast_rows", "cast_round", "cast_reach", "cast_round_reach", "cast_offset"]

    /// A cast sheet's offsets as its member's read worked them out, px, one a point in the grid's order.
    struct CastOffsets {
        let distances: [Double]
    }
    static let freeAround = 8 ... 256, freeStations = 2 ... 128, freeSteps = 1 ... 64
    static let freeDefaultAround = 64, freeDefaultStations = 16, freeDefaultSteps = 2

    /// A free mesh's whole number at `key`, held to `range`; `fallback` where it writes none.
    static func freeWhole(_ t: Table, _ key: String, _ fallback: Int, in range: ClosedRange<Int>, what: String) throws -> Int {
        guard t.has(key) else { return fallback }
        guard let d = try? t.number(key), d == d.rounded(), let n = Int(exactly: d), range.contains(n) else {
            throw LivenError("\(t.here(key)) is \(what), a whole number from \(range.lowerBound) to \(range.upperBound)")
        }
        return n
    }

    /// Refuses, when the shape is read, what a mesh of rings in space does not take, and `land` on a mesh that
    /// writes no `surface`.
    static func checkFree(_ t: Table) throws {
        guard t.has("surface") else {
            if t.has("land") {
                throw LivenError("\(t.here("land")): `land` sets a ring of a mesh of rings in space down on other meshes, and this mesh writes no `surface`")
            }
            if t.has("cast") {
                throw LivenError("\(t.here("cast")): `cast` sets a mesh of rings in space down on other meshes, and this mesh writes no `surface`")
            }
            for key in castKeys where t.has(key) {
                throw LivenError("\(t.here(key)): `\(key)` goes with `cast`, the meshes a mesh of rings in space is set down on, and this mesh writes no `surface`")
            }
            return
        }
        if !t.has("cast") {
            for key in castKeys where t.has(key) {
                throw LivenError("\(t.here(key)): `\(key)` goes with `cast`, the meshes this mesh is set down on, and it writes none")
            }
        }
        let reasons: [(keys: [String], why: String)] = [
            (["rings", "wrap", "d"], "a mesh is made one way: from `rings` along an axis, by wrapping others, from a path `d`, or from a `surface` of rings in space"),
            (["axis", "front"], "a mesh of rings in space has no axis: its rings stand where its `surface` gives them"),
            (["blend"], "`blend` spreads the turn of a mesh bent through parts, and a mesh of rings in space bends through none"),
            (["cut", "cut_at", "cut_and", "cut_and_at"], "its ends are open already; a mesh of rings in space is not cut by a plane"),
            (t.has("cast") ? [] : ["bridge"], "`bridge` goes with `wrap`, the meshes a mesh wraps, or with `cast`, the meshes a mesh of rings in space is set down on, and this mesh writes neither"),
            (["over", "address"], "a mesh of rings in space grows from no mesh; land a ring on one with `land`"),
            (["thick", "rule"], "`thick` and `rule` stand a mesh extruded from a path `d`; a mesh of rings in space takes neither"),
        ]
        for (keys, why) in reasons {
            for key in keys where t.has(key) { throw LivenError("\(t.here(key)): \(why)") }
        }
    }

    /// Reads `land`, a list of at most two entries, one an end ring: `{ ring = "first" | "last", on = [ { mesh =
    /// "<id>", depth = <px> }, … ], reach = <share> }`. None where the mesh writes no `land`.
    static func readLand(_ t: Table) throws -> [FreeSurface.Land] {
        guard t.has("land") else { return [] }
        let shape = "each `{ ring = \"first\" | \"last\", on = [ { mesh = \"<id>\", depth = <px> } ] }`"
        guard let raw = t.values["land"] as? [Any], !raw.isEmpty else {
            throw LivenError("\(t.here("land")) is a list of the rings this mesh sets down on other meshes, \(shape)")
        }
        var out: [FreeSurface.Land] = []
        for (k, v) in raw.enumerated() {
            let path = "\(t.path).land[\(k)]"
            guard let values = v as? [String: Any] else {
                throw LivenError("`\(path)` is a ring this mesh sets down on other meshes, `{ ring = \"first\" | \"last\", on = [ { mesh = \"<id>\", depth = <px> } ] }`")
            }
            let e = Table(values, path: path)
            try e.only(["ring", "on", "reach"])
            let ring = try e.require("ring", try e.string("ring"))
            guard ring == "first" || ring == "last" else {
                throw LivenError("\(e.here("ring")) is `\(ring)`: a ring that is landed is an end ring, \"first\" or \"last\"")
            }
            if let before = out.firstIndex(where: { $0.ring == ring }) {
                throw LivenError("\(e.here("ring")) is \"\(ring)\", which `\(t.path).land[\(before)]` lands already: a ring is landed once, on every mesh its `on` names")
            }
            guard let on = e.values["on"] as? [Any], !on.isEmpty else {
                throw LivenError("\(e.here("on")) is the meshes the ring is set down on, one or more `{ mesh = \"<id>\", depth = <px> }`")
            }
            let sources = try on.enumerated().map { j, w -> Wrapping.Source in
                let at = "\(path).on[\(j)]"
                guard let entry = w as? [String: Any] else {
                    throw LivenError("`\(at)` is a mesh the ring is set down on, `{ mesh = \"<id>\", depth = <px> }`")
                }
                let s = Table(entry, path: at)
                try s.only(["mesh", "depth"])
                let mesh = try s.require("mesh", try s.string("mesh"))
                let depth = try s.require("depth", try s.number("depth"))
                guard depth >= 0, depth.isFinite else {
                    throw LivenError("\(s.here("depth")) is how far, px, the ring stands off `\(mesh)` square to its surface, 0 or more")
                }
                return Wrapping.Source(mesh: mesh, depth: depth)
            }
            let reach = try e.number("reach") ?? 1
            guard reach > 0, reach <= 1 else {
                throw LivenError("\(e.here("reach")) is the share of the surface, from the landed ring, over which its move dies away, more than 0 and at most 1")
            }
            out.append(FreeSurface.Land(last: ring == "last", sources: sources, reach: reach))
        }
        return out
    }

    /// Reads `cast`, the meshes a mesh of `rows` rings of `around` points is set down on whole, `[{ mesh = "<id>",
    /// depth = <px> }, …]`, with the measures written beside it: `behind`, px, how far behind each point its ray
    /// starts; `bridge`, px, the ball its hollows are spanned by; `cast_rows = [first, last]`, the rings that are
    /// cast, and `cast_round = [first, count]`, the points round each, wrapping; `cast_reach = [first, last]`, the
    /// rings at each end of the span over which the cast eases to the written sheet, and `cast_round_reach`, the
    /// points; and `cast_offset`, the name of a `fn` whose distances its member's read wrote onto the table. Nil
    /// where the mesh writes no `cast`.
    static func readCast(_ t: Table, rows: Int, around: Int) throws -> FreeSurface.Cast? {
        guard t.has("cast") else { return nil }
        let entry = "`{ mesh = \"<id>\", depth = <px> }`"
        guard let raw = t.values["cast"] as? [Any], !raw.isEmpty else {
            throw LivenError("\(t.here("cast")) is the meshes this mesh is set down on, one or more \(entry)")
        }
        let sources = try raw.enumerated().map { k, v -> Wrapping.Source in
            let at = "\(t.path).cast[\(k)]"
            guard let values = v as? [String: Any] else { throw LivenError("`\(at)` is a mesh this mesh is set down on, \(entry)") }
            let s = Table(values, path: at)
            try s.only(["mesh", "depth"])
            let mesh = try s.require("mesh", try s.string("mesh"))
            let depth = try s.require("depth", try s.number("depth"))
            guard depth >= 0, depth.isFinite else {
                throw LivenError("\(s.here("depth")) is how far, px, the sheet stands off `\(mesh)` square to its surface, 0 or more")
            }
            return Wrapping.Source(mesh: mesh, depth: depth)
        }
        let behind = try t.require("behind", try t.number("behind"))
        guard behind >= 0, behind.isFinite else {
            throw LivenError("\(t.here("behind")) is how far, px, behind each point of the sheet its ray starts, which is how far in a point may move, 0 or more")
        }
        let bridge = try t.number("bridge") ?? 0
        guard bridge >= 0, bridge.isFinite else {
            throw LivenError("\(t.here("bridge")) is the radius, px, of the ball rolled over the cast sheet to span its hollows, 0 or more")
        }
        /// The two numbers at `key`, or nil where it is not written.
        func pair(_ key: String, _ what: String) throws -> (Double, Double)? {
            guard t.has(key) else { return nil }
            guard let a = t.values[key] as? [Any], a.count == 2, let x = Table.double(a[0]), let y = Table.double(a[1]), x.isFinite, y.isFinite else {
                throw LivenError("\(t.here(key)) is \(what)")
            }
            return (x, y)
        }
        func whole(_ d: Double) -> Int? { d == d.rounded() ? Int(exactly: d) : nil }
        var span: SheetCast.Span?
        if ["cast_rows", "cast_round", "cast_reach", "cast_round_reach"].contains(where: t.has) {
            var some = SheetCast.Span(rows: 0 ... rows - 1, column: 0, columns: around)
            let rowsWhat = "the rings that are cast, `[first, last]`, whole numbers from 0 to \(rows - 1), the mesh's last ring"
            if let (a, b) = try pair("cast_rows", rowsWhat) {
                guard let first = whole(a), let last = whole(b), first >= 0, first <= last, last < rows else { throw LivenError("\(t.here("cast_rows")) is \(rowsWhat)") }
                some.rows = first ... last
            }
            let roundWhat = "the points round each ring that are cast, `[first, count]`, whole numbers, `first` from 0 to \(around - 1) and `count` from 1 to \(around), counted on past the last point to the first"
            if let (a, b) = try pair("cast_round", roundWhat) {
                guard let first = whole(a), let count = whole(b), first >= 0, first < around, count >= 1, count <= around else {
                    throw LivenError("\(t.here("cast_round")) is \(roundWhat)")
                }
                (some.column, some.columns) = (first, count)
            }
            let most = Double(some.rows.count - 1)
            let reachWhat = "the rings at the first and at the last end of the cast rings over which the cast eases to the sheet as written, `[first, last]`, each from 0 to \(CastMembers.written(most)), the rings between the two ends"
            if let (a, b) = try pair("cast_reach", reachWhat) {
                guard a >= 0, b >= 0, a <= most, b <= most else { throw LivenError("\(t.here("cast_reach")) is \(reachWhat)") }
                some.rowReach = SIMD2(a, b)
            }
            if t.has("cast_round_reach") {
                guard some.columns < around else {
                    throw LivenError("\(t.here("cast_round_reach")): every point round is cast, so the cast has no end round to ease at; give `cast_round` the points it covers")
                }
                let mostRound = Double(some.columns - 1)
                let what = "the points at the first and at the last end of the cast points round over which the cast eases to the sheet as written, `[first, last]`, each from 0 to \(CastMembers.written(mostRound)), the points between the two ends"
                guard let (a, b) = try pair("cast_round_reach", what), a >= 0, b >= 0, a <= mostRound, b <= mostRound else { throw LivenError("\(t.here("cast_round_reach")) is \(what)") }
                some.columnReach = SIMD2(a, b)
            }
            span = some
        }
        var offsets: [Double]?
        if t.has("cast_offset") {
            guard let name = t.values["cast_offset"] as? String else {
                throw LivenError("\(t.here("cast_offset")) is the name of a `fn` of its member's `bingo` block, `fn <name>(round, along)`, which gives the distance, px, added to each point of the cast sheet along the way it faces")
            }
            guard let grid = t.values[castOffsetsKey] as? CastOffsets, grid.distances.count == rows * around else {
                throw LivenError("\(t.here("cast_offset")) names `\(name)`: a cast sheet's offsets are given by a `fn` of a cast member's `bingo` block, so the mesh is a shape of a member in depth")
            }
            offsets = grid.distances
        }
        return FreeSurface.Cast(sources: sources, measures: SheetCast.Measures(behind: behind, bridge: bridge, span: span, offsets: offsets))
    }

    /// A free mesh's spec, from the grid its member's read wrote onto its table with its `around`, `steps`, `rim`
    /// and `hollow`, and its girth: twice the farthest any point of the grid stands from its ring's mean.
    static func readFree(_ t: Table) throws -> (spec: LoftSpec, girth: Double) {
        guard let name = t.values["surface"] as? String else {
            throw LivenError("\(t.here("surface")) is the name of a `fn` of its member's `bingo` block, `fn <name>(round, along)`, which gives each point of the surface as `[x, y, z]`")
        }
        guard let grid = t.values[gridKey] as? FreePoints else {
            throw LivenError("\(t.here("surface")) names `\(name)`: a surface of rings in space is given by a `fn` of a cast member's `bingo` block, so the mesh is a shape of a member in depth")
        }
        let around = try freeWhole(t, "around", freeDefaultAround, in: freeAround, what: "how many points are worked out round each ring")
        let steps = try freeWhole(t, "steps", freeDefaultSteps, in: freeSteps, what: "how many samples are drawn between two rings")
        let rim = try t.number("rim") ?? 0
        guard rim >= 0, rim.isFinite else {
            throw LivenError("\(t.here("rim")) is how thick the mesh reads at each open edge, px, 0 or more")
        }
        var spec = LoftSpec(free: LoftSpec.Free(rows: grid.points.count / around, around: around, points: grid, rim: rim), steps: steps)
        if t.has("hollow") {
            let depth = try t.number("hollow") ?? 0
            guard depth.isFinite, depth >= 0 else {
                throw LivenError("\(t.here("hollow")) is the depth, px, a relief sunk in the mesh stands under its ringed surface for each tone deeper it is painted, 0 or more")
            }
            spec.hollow = depth
        }
        (spec.soften, spec.softenMap) = try softening(t)
        var farthest = 0.0
        for r in 0 ..< grid.points.count / around {
            let row = grid.points[r * around ..< (r + 1) * around]
            let mean = row.reduce(SIMD3<Double>.zero, +) / Double(around)
            for p in row { farthest = max(farthest, simd_length(p - mean)) }
        }
        return (spec, 2 * farthest)
    }
}

extension Scene {
    /// Each mesh that lands a ring, by shape index, with the meshes each of its `land` entries names in the order
    /// written: each the mesh of its own use whose `id` the entry names, by a wrap's rules (`Scene.sourceMesh`).
    static func landSources(actors: [Actor], places: [Int: FormPlace], table: (Int) -> Table, leftOut: [String: String]) throws -> [Int: [[Int]]] {
        var out: [Int: [[Int]]] = [:]
        let landed = places.keys.sorted().filter { (actors[$0].shape as? MeshShape)?.free?.lands == true }
        guard !landed.isEmpty else { return out }
        let wraps = Set(places.keys.filter { (actors[$0].shape as? MeshShape)?.wrap != nil })
        let family = wrapFamily(places: places, wraps: wraps)
        for n in landed {
            let free = (actors[n].shape as! MeshShape).free!, t = table(n)
            out[n] = try free.landings.enumerated().map { k, land in
                try land.sources.enumerated().map { j, source in
                    try sourceMesh(source.mesh, at: "`\(t.path).land[\(k)].on[\(j)].mesh`", of: n, as: .landed, actors: actors, places: places,
                                   table: table, leftOut: leftOut, family: family)
                }
            }
        }
        return out
    }

    /// Each mesh that is cast, by shape index, with the meshes its `cast` names in the order written, each found by
    /// a wrap's rules (`Scene.sourceMesh`).
    static func castSources(actors: [Actor], places: [Int: FormPlace], table: (Int) -> Table, leftOut: [String: String]) throws -> [Int: [Int]] {
        var out: [Int: [Int]] = [:]
        let cast = places.keys.sorted().filter { (actors[$0].shape as? MeshShape)?.free?.cast != nil }
        guard !cast.isEmpty else { return out }
        let wraps = Set(places.keys.filter { (actors[$0].shape as? MeshShape)?.wrap != nil })
        let family = wrapFamily(places: places, wraps: wraps)
        for n in cast {
            let sheet = (actors[n].shape as! MeshShape).free!.cast!, t = table(n)
            out[n] = try sheet.sources.enumerated().map { k, source in
                try sourceMesh(source.mesh, at: "`\(t.path).cast[\(k)].mesh`", of: n, as: .cast, actors: actors, places: places,
                               table: table, leftOut: leftOut, family: family)
            }
        }
        return out
    }

    /// How much of a landed ring's move a row takes, `distance` in share of the surface from that ring: all of it
    /// at the ring, none from `reach` on, eased between.
    static func landWeight(distance: Double, reach: Double) -> Double {
        let s = min(1, max(0, distance / reach))
        return 1 - s * s * (3 - 2 * s)
    }

    /// Mesh `n`, written as a surface of rings in space, lofted once the meshes it names are made. Its written grid
    /// is first cast whole onto its `cast` sources as they rest, where it writes `cast` (the engine's `SheetCast`);
    /// then each `land` entry's ring of that grid is landed on its `sources`, and each point's move added to its
    /// column's other rows by `landWeight`, so a landed ring stands where `land` puts it. Both are kept by
    /// `SurfaceCache` for every load whose numbers are the same. Nil while a source waits to be made.
    static func landed(_ n: Int, cast: [Int]?, sources: [[Int]], actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig], out: [Int: Rooted],
                       carried: Carried?, table: (Int) -> Table) throws -> Rooted? {
        guard let surface = (actors[n].shape as? MeshShape)?.free, let free = surface.spec.free, sources.count == surface.landings.count else { return nil }
        let t = table(n), rows = free.rows, around = free.around
        var written = free.points.points
        if let sheet = surface.cast {
            guard let cast, let placed = wrapPlaced(n, sources: cast, depths: sheet.sources.map(\.depth), actors: actors, places: places, useRigs: useRigs,
                                                    out: out) else { return nil }
            do {
                let key = SheetCastKey(rows: rows, around: around, points: written, measures: sheet.measures, sources: placed)
                written = try SurfaceCache.shared.sheetCast(for: key) { placed }.points
            } catch {
                throw LivenError("\(t.here("cast")): \(error)")
            }
        }
        var grid = written
        for (k, land) in surface.landings.enumerated() {
            guard let placed = wrapPlaced(n, sources: sources[k], depths: land.sources.map(\.depth), actors: actors, places: places, useRigs: useRigs,
                                          out: out) else { return nil }
            let ring = land.last ? rows - 1 : 0
            let row = Array(written[ring * around ..< (ring + 1) * around])
            let here = "`\(t.path).land[\(k)]`"
            let set: [SIMD3<Double>]
            do {
                set = try SurfaceCache.shared.landing(for: LandingKey(points: row, sources: placed)) { placed }
            } catch let refusal as Landing.Refusal {
                let a = land.sources[refusal.first].mesh, b = land.sources[refusal.second].mesh
                let degrees = CastMembers.written(360 * Double(refusal.point) / Double(around))
                throw LivenError("\(here): ring \(land.ring) at \(degrees)° round stands in the crease of `\(a)` and `\(b)`, \(CastMembers.written((refusal.inside * 1000).rounded() / 1000)) px inside `\(b)`'s cover: move the ring or land it on one of them")
            } catch {
                throw LivenError("\(here): \(error)")
            }
            for r in 0 ..< rows {
                let weight = landWeight(distance: Double(abs(r - ring)) / Double(rows - 1), reach: land.reach)
                guard weight > 0 else { continue }
                for c in 0 ..< around { grid[r * around + c] += weight * (set[c] - row[c]) }
            }
        }
        var spec = surface.spec
        spec.free?.points = FreePoints(grid)
        do {
            let (loft, mesh) = try SurfaceCache.shared.mesh(for: spec)
            return Rooted(loft: loft, mesh: mesh, carried: carried)
        } catch {
            throw LivenError(surface.lands ? "\(t.here("land")): once its rings are landed, \(error)" : "\(t.here("cast")): once it is cast, \(error)")
        }
    }
}

extension BingoValues {
    /// The grid of a mesh written as a surface of rings in space, worked out in `scope`, its member's use's own: for
    /// a worked shape `values` whose `kind` is `mesh` and whose `surface` names a `fn`, that function at
    /// `(c / around, r / (stations - 1))` for each of `around` places round each of `stations` rings, row by row.
    /// Nil for any other shape. The `fn`'s flat routine is run at each place (`sampled`), in a copy of the scope that
    /// keeps no call by its arguments, since nothing reads those answers again; the scope's kept `let`s still
    /// answer. Where that gives no whole grid of points, one formula works the grid out, and words every refusal.
    static func surfaceGrid(_ values: [String: Any], at place: String, in scope: Bingo.Scope) throws -> FreePoints? {
        guard values["kind"] as? String == "mesh", let name = values["surface"] as? String else { return nil }
        let t = Table(values, path: place)
        let around = try MeshShape.freeWhole(t, "around", MeshShape.freeDefaultAround, in: MeshShape.freeAround, what: "how many points are worked out round each ring")
        let stations = try MeshShape.freeWhole(t, "stations", MeshShape.freeDefaultStations, in: MeshShape.freeStations, what: "how many rings are worked out")
        let letters = name.unicodeScalars
        guard let first = letters.first, !("0" ... "9").contains(first),
              letters.allSatisfy({ $0 == "_" || ("a" ... "z").contains($0) || ("A" ... "Z").contains($0) || ("0" ... "9").contains($0) }) else {
            throw LivenError("\(t.here("surface")) is `\(name)`: `surface` is the name of a `fn`, `fn <name>(round, along)`, written as it stands")
        }
        guard let function = scope.program.functions[name] else {
            throw LivenError("\(t.here("surface")) is `\(name)`, which is no `fn` of its member's `bingo` block: a surface of rings in space is given by `fn \(name)(round, along)`, each a share from 0 to 1, as a point `[x, y, z]`")
        }
        guard function.params.count == 2 else {
            throw LivenError("\(t.here("surface")) is `\(name)`, written `fn \(function.signature)`: a surface is a `fn` of two numbers, `(round, along)`, each a share from 0 to 1")
        }
        var quiet = scope
        quiet.keepsCalls = false
        func spot(_ c: String, _ r: String) -> String { "\(name)(\(c) / \(around), \(r) / (\(stations) - 1))" }
        func refusal(_ why: String, ring: Int, round: Int) -> LivenError {
            LivenError("\(t.here("surface")) is `\(name)`: at ring \(ring), place \(round) round, \(name)(\(CastMembers.written(Double(round) / Double(around))), \(CastMembers.written(Double(ring) / Double(stations - 1)))) \(why)")
        }
        /// The point a value is, or why it is none.
        func point(_ v: Bingo.Value) -> Result<SIMD3<Double>, Kind> {
            guard case .point3(let x, let y, let z) = v else {
                switch v {
                case .number: return .failure(Kind("a number"))
                case .point: return .failure(Kind("a flat point of two numbers"))
                case .word: return .failure(Kind("a word"))
                case .list: return .failure(Kind("a list"))
                default: return .failure(Kind("no point"))
                }
            }
            guard x.isFinite, y.isFinite, z.isFinite else { return .failure(Kind("a point that is not finite")) }
            return .success(SIMD3(x, y, z))
        }
        var points: [SIMD3<Double>] = []
        points.reserveCapacity(stations * around)
        let stopped = sampled(name, around: around, rows: stations, in: quiet) { v in
            guard case .point3(let x, let y, let z) = v else { return false }
            points.append(SIMD3(x, y, z))
            return true
        }
        guard let stopped else { return FreePoints(points) }
        points.removeAll(keepingCapacity: true)
        let worked: Bingo.Value
        do {
            worked = try Bingo.evaluate("= list(surfacerow, \(stations), list(surfacespot, \(around), \(spot("surfacespot", "surfacerow"))))", in: quiet)
        } catch let failure as Bingo.Failure {
            // The one formula says only that it failed: find the first place that does, a ring and then a place,
            // from the ring the flat routine stopped at, since every ring before it gave its points.
            for r in stopped.ring ..< stations {
                guard (try? Bingo.evaluate("= list(surfacespot, \(around), \(spot("surfacespot", "\(r)")))", in: quiet)) == nil else { continue }
                for c in 0 ..< around {
                    do { _ = try Bingo.evaluate("= " + spot("\(c)", "\(r)"), in: quiet) } catch let inner as Bingo.Failure {
                        throw refusal("fails: \(inner.expected)", ring: r, round: c)
                    }
                }
            }
            throw LivenError("\(t.here("surface")) is `\(name)`: \(failure)")
        }
        guard case .list(let rows) = worked, rows.count == stations else {
            throw LivenError("\(t.here("surface")) is `\(name)`: it gives no grid of \(stations) rings")
        }
        for (r, row) in rows.enumerated() {
            guard case .list(let spots) = row, spots.count == around else {
                // A ring worked out as one value: every place round it gave a number, which `list` made a point of.
                throw refusal("gives a number where a surface gives a point in depth, `[x, y, z]`", ring: r, round: 0)
            }
            for (c, v) in spots.enumerated() {
                switch point(v) {
                case .success(let p): points.append(p)
                case .failure(let kind): throw refusal("gives \(kind.words) where a surface gives a point in depth, `[x, y, z]`", ring: r, round: c)
                }
            }
        }
        return FreePoints(points)
    }

    /// A worked shape with its grid written onto it where it is a mesh written as a surface of rings in space,
    /// sampled where its function's scope is; any other shape as it was.
    static func surfaced(_ values: [String: Any], at place: String, in scope: Bingo.Scope) throws -> [String: Any] {
        // A cage samples nothing: what it takes none of is refused by name when the mesh is read.
        guard values["cage"] == nil else { return values }
        let grid = try surfaceGrid(values, at: place, in: scope), soften = try softenGrid(values, at: place, in: scope)
        let offsets = try castOffsets(values, at: place, in: scope)
        guard grid != nil || soften != nil || offsets != nil else { return values }
        var out = values
        if let grid { out[MeshShape.gridKey] = grid }
        if let soften { out[MeshShape.softenGridKey] = soften }
        if let offsets { out[MeshShape.castOffsetsKey] = offsets }
        return out
    }

    /// The offsets of a mesh of rings in space whose `cast_offset` names a `fn` of its member's `bingo` block,
    /// worked out in `scope`: that function, `fn <name>(round, along)`, each a share from 0 to 1, giving the
    /// distance in px at each place of the mesh's own grid. Nil for any other shape.
    static func castOffsets(_ values: [String: Any], at place: String, in scope: Bingo.Scope) throws -> MeshShape.CastOffsets? {
        // Without a `surface` and a `cast` the key is refused where the shape is read.
        guard values["kind"] as? String == "mesh", values["surface"] is String, values["cast"] != nil, let name = values["cast_offset"] as? String else { return nil }
        let t = Table(values, path: place)
        let around = try MeshShape.freeWhole(t, "around", MeshShape.freeDefaultAround, in: MeshShape.freeAround, what: "how many points are worked out round each ring")
        let rows = try MeshShape.freeWhole(t, "stations", MeshShape.freeDefaultStations, in: MeshShape.freeStations, what: "how many rings are worked out")
        let what = "`cast_offset` is the name of a `fn`, `fn <name>(round, along)`, each a share from 0 to 1, that gives the distance in px added to the cast sheet at each place"
        let letters = name.unicodeScalars
        guard let first = letters.first, !("0" ... "9").contains(first),
              letters.allSatisfy({ $0 == "_" || ("a" ... "z").contains($0) || ("A" ... "Z").contains($0) || ("0" ... "9").contains($0) }) else {
            throw LivenError("\(t.here("cast_offset")) is `\(name)`: \(what)")
        }
        guard let function = scope.program.functions[name] else {
            throw LivenError("\(t.here("cast_offset")) is `\(name)`, which is no `fn` of its member's `bingo` block: \(what)")
        }
        guard function.params.count == 2 else {
            throw LivenError("\(t.here("cast_offset")) is `\(name)`, written `fn \(function.signature)`: \(what)")
        }
        var quiet = scope
        quiet.keepsCalls = false
        var distances: [Double] = []
        distances.reserveCapacity(rows * around)
        let stopped = sampled(name, around: around, rows: rows, in: quiet) { v in
            guard case .number(let d) = v else { return false }
            distances.append(d)
            return true
        }
        if stopped == nil { return MeshShape.CastOffsets(distances: distances) }
        distances.removeAll(keepingCapacity: true)
        let worked: Bingo.Value
        do {
            worked = try Bingo.evaluate("= list(castrow, \(rows), list(castspot, \(around), \(name)(castspot / \(around), castrow / (\(rows) - 1))))", in: quiet)
        } catch {
            throw LivenError("\(t.here("cast_offset")) is `\(name)`: \(error)")
        }
        if case .list(let lines) = worked {
            for line in lines {
                guard case .list(let spots) = line else { continue }
                for spot in spots {
                    guard case .number(let d) = spot, d.isFinite else {
                        throw LivenError("\(t.here("cast_offset")) is `\(name)`, which gives \(spot) at a place: it gives a distance in px there, a number")
                    }
                    distances.append(d)
                }
            }
        }
        guard distances.count == rows * around else {
            throw LivenError("\(t.here("cast_offset")) is `\(name)`: it gives no distance at each of \(around) places round \(rows) rings; a distance is a number")
        }
        return MeshShape.CastOffsets(distances: distances)
    }

    /// The map of a mesh whose `soften` names a `fn` of its member's `bingo` block, worked out in `scope`: that
    /// function, `fn <name>(round, along)`, each a share from 0 to 1, giving the distance in px at each place, at
    /// the places a surface of rings in space is written at or else `softenAround` round by `softenRows` along. Nil
    /// for any other shape.
    static func softenGrid(_ values: [String: Any], at place: String, in scope: Bingo.Scope) throws -> SoftenMap? {
        guard values["kind"] as? String == "mesh", let name = values["soften"] as? String else { return nil }
        let t = Table(values, path: place)
        var around = MeshShape.softenAround, rows = MeshShape.softenRows
        if values["surface"] is String {
            around = try MeshShape.freeWhole(t, "around", MeshShape.freeDefaultAround, in: MeshShape.freeAround, what: "how many points are worked out round each ring")
            rows = try MeshShape.freeWhole(t, "stations", MeshShape.freeDefaultStations, in: MeshShape.freeStations, what: "how many rings are worked out")
        }
        let what = "`soften` is a distance in px or the name of a `fn`, `fn <name>(round, along)`, each a share from 0 to 1, that gives the distance at each place"
        let letters = name.unicodeScalars
        guard let first = letters.first, !("0" ... "9").contains(first),
              letters.allSatisfy({ $0 == "_" || ("a" ... "z").contains($0) || ("A" ... "Z").contains($0) || ("0" ... "9").contains($0) }) else {
            throw LivenError("\(t.here("soften")) is `\(name)`: \(what)")
        }
        guard let function = scope.program.functions[name] else {
            throw LivenError("\(t.here("soften")) is `\(name)`, which is no `fn` of its member's `bingo` block: \(what)")
        }
        guard function.params.count == 2 else {
            throw LivenError("\(t.here("soften")) is `\(name)`, written `fn \(function.signature)`: \(what)")
        }
        var quiet = scope
        quiet.keepsCalls = false
        var distances: [Double] = []
        distances.reserveCapacity(rows * around)
        let stopped = sampled(name, around: around, rows: rows, in: quiet) { v in
            guard case .number(let d) = v, d >= 0 else { return false }
            distances.append(d)
            return true
        }
        if stopped == nil, let map = SoftenMap(rows: rows, around: around, distances: distances) { return map }
        distances.removeAll(keepingCapacity: true)
        let worked: Bingo.Value
        do {
            worked = try Bingo.evaluate("= list(softenrow, \(rows), list(softenspot, \(around), \(name)(softenspot / \(around), softenrow / (\(rows) - 1))))", in: quiet)
        } catch {
            throw LivenError("\(t.here("soften")) is `\(name)`: \(error)")
        }
        if case .list(let lines) = worked {
            for line in lines {
                guard case .list(let spots) = line else { continue }
                for spot in spots {
                    guard case .number(let d) = spot, d.isFinite, d >= 0 else {
                        throw LivenError("\(t.here("soften")) is `\(name)`, which gives \(spot) at a place: it gives a distance in px there, a number of 0 or more")
                    }
                    distances.append(d)
                }
            }
        }
        guard let map = SoftenMap(rows: rows, around: around, distances: distances) else {
            throw LivenError("\(t.here("soften")) is `\(name)`: it gives no distance at each of \(around) places round \(rows) rows; a distance is a number of 0 or more")
        }
        return map
    }

    /// The file's `fn` `name` of two numbers run at each place of a grid on the flat program `scope` holds, row by
    /// row, each value handed to `take` (`Bingo.Compiled.sample`): nil where every place was taken, and else the
    /// first place that was not, the grid then worked out by its one formula on the tree. A scope that holds no
    /// flat program, and a grid whose rings one `list` would not hold or would read as a point, stop at once.
    private static func sampled(_ name: String, around: Int, rows: Int, in scope: Bingo.Scope, _ take: (Bingo.Value) -> Bool) -> (ring: Int, round: Int)? {
        guard scope.flat, scope.now == nil, let token = scope.keptToken, around > 3, around <= Bingo.totalLimit, rows <= Bingo.totalLimit else { return (0, 0) }
        let held = Bingo.Context.Held(scope)
        return token.compiled(held.scope).sample(Bingo.Symbol(name), around: around, rows: rows, held, take)
    }

    /// What a surface's function gave that is no point in depth, in words.
    private struct Kind: Error {
        let words: String
        init(_ words: String) { self.words = words }
    }
}
