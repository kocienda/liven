import Foundation
import LivenEngine
import simd

extension MeshShape {
    /// A mesh written as a cage: control points in depth in its part's space and the faces between them, smoothed by
    /// the engine's `Cage` into a surface of any shape, open borders, holes and creases allowed. It is written in the
    /// place of `rings`, `wrap`, `surface` and `d`, as one table:
    ///
    ///     cage = { points = [[x, y, z], { name = "tip", at = [x, y, z] }, …],
    ///              faces = [[0, 1, "tip"], …], creases = [["tip", 1], …], seams = [["tip", 0], …] }
    ///
    /// Each point is three numbers or a table with its `at` and any of its `name`, its `land`, the meshes it is set
    /// down on with a depth each, and its `shares`, the parts it goes with and by how much; a face is three or more
    /// corners and a crease or a seam two ends, each a point by its place in `points`, counted from 0, or by its name.
    /// A cage that writes `seams`, the edges its chart is cut along, or pins a point to a place on its chart with that
    /// point's `chart = [x, y]`, has a chart (`CageChart`), its surface laid flat in px of its own lengths, unfolded
    /// when it is made: the `lay` a pattern laid on its surface is drawn by.
    struct Caged {
        /// The points as written and the arrangement their faces and creases give, checked once.
        let cage: Cage
        /// Each point's name, by its place in `points`; nil for a point written as three numbers.
        let names: [String?]
        /// Each point's `land`, the meshes it is set down on with the depth it stands off each; empty for a point
        /// that stands where it is written.
        var lands: [[Wrapping.Source]] = []
        /// Each point's written `shares`, the parts it goes with by name and how much of it each takes, sorted by
        /// name; nil for a point that writes none.
        var shares: [[WrittenShare]?] = []
        /// The `id`s of the meshes it shades into across its border (`into`), in the order written; empty for none.
        var into: [String] = []
        /// The edges its chart is cut along (`seams`), in the order written.
        var seams: [Cage.Edge] = []
        /// The points pinned to a place of their own on its chart (`chart` on a point), px, by their place in `points`.
        var pins: [Int: SIMD2<Double>] = [:]
        /// Whether it has a chart: it writes `seams`, even none, or pins a point.
        var charted = false

        /// Whether any point is set down on other meshes, so the cage is made once those are.
        var waits: Bool { lands.contains { !$0.isEmpty } }
    }

    /// One of a cage point's written shares: a part of its member and how much of the point goes with it.
    struct WrittenShare: Equatable {
        let part: String
        let share: Double
    }

    /// Whether a lit mesh writes a pattern of its material's kinds (`PatternKind`) as its `pattern` table, or one with no
    /// kind that lays itself over its material's: its finish's, read in the lit fragment, and not the stripes, bands or
    /// checks its tones lay by its address.
    static func writesMaterialPattern(_ t: Table) -> Bool {
        guard t.values["finish"] as? String == "lit", let p = try? t.table("pattern") else { return false }
        guard let kind = p.values["kind"] as? String else { return true }
        return PatternKind.named(kind) != nil
    }

    /// Whether a mesh is written as a cage.
    static func writesCage(_ t: Table) -> Bool { t.has("cage") }

    /// Whether a mesh is written as a cage with a chart: its `cage` writes `seams`, even none, or a point that pins its
    /// place on the chart with `chart`.
    static func writesChart(_ t: Table) -> Bool {
        guard let c = t.values["cage"] as? [String: Any] else { return false }
        return c["seams"] != nil || (c["points"] as? [Any])?.contains { ($0 as? [String: Any])?["chart"] != nil } == true
    }

    /// The keys a cage takes none of, each with the reason it says.
    static let cageRefusals: [(keys: [String], why: String)] = [
        (["rings", "wrap", "surface", "d"], "a mesh is made one way: from `rings` along an axis, by wrapping others, from a `surface` of rings in space, from a path `d`, or from a `cage` of points and faces"),
        (["axis", "front", "blend"], "a cage has no axis: its points stand where `cage.points` writes them, in its part's space"),
        (["around", "steps", "stations"], "a cage is smoothed to the size it is drawn at, and is sampled by no count of its own"),
        (["pattern"], "a pattern is laid by a loft's address, and a cage has none"),
        (["over", "address"], "a cage grows from no mesh"),
        (["hollow"], "`hollow` tones a relief sunk in a loft, and a cage takes no relief"),
        (["soften"], "`soften` smooths the tones of a mesh lofted on a grid, and a cage's surface is smooth already"),
        (["rim"], "a cage's open border is the surface's edge, with no wall"),
        (["cut", "cut_at", "cut_and", "cut_and_at"], "a cage is not cut by a plane; leave out the faces it should not have"),
        (["thick", "rule"], "`thick` and `rule` stand a mesh extruded from a path `d`"),
        (["land"], "a cage's points are set down on other meshes one by one, each by its own `land`"),
        (["cast", "bridge"] + castKeys, "it goes with a mesh of rings in space set down whole on other meshes, and a cage's points are set down one by one, each by its own `land`"),
    ]

    /// A cage's `into`, one mesh's `id` or a list of them, and its `meld`, how far from where it meets each, px, its
    /// painted normals are blended toward that one's: either written without the other refused, as is a name written
    /// twice. No names and 0 where it writes neither.
    static func cageMelding(_ t: Table) throws -> (meld: Double, into: [String]) {
        let ids = "one mesh's `id` or a list of them, the meshes this cage shades into where it meets them"
        var into: [String] = []
        if t.has("into") {
            if let one = t.values["into"] as? String {
                into = [one]
            } else if let list = t.values["into"] as? [Any], !list.isEmpty, let names = list as? [String] {
                into = names
            } else {
                throw LivenError("\(t.here("into")) is \(ids)")
            }
            guard into.allSatisfy({ !$0.isEmpty }) else { throw LivenError("\(t.here("into")) is \(ids)") }
            if let twice = into.enumerated().first(where: { k, n in into[..<k].contains(n) }) {
                throw LivenError("\(t.here("into")) names `\(twice.element)` twice: a cage shades into each mesh once")
            }
        }
        let meld = try t.number("meld") ?? 0
        guard meld >= 0, meld.isFinite else {
            throw LivenError("\(t.here("meld")) is how far from where it meets them, px, a cage is shaded into the meshes its `into` names, more than 0")
        }
        if !into.isEmpty, meld == 0 {
            throw LivenError("\(t.here("into")): give `meld`, how far from where it meets them, px, this cage is shaded into the meshes it names")
        }
        if into.isEmpty, t.has("meld") {
            throw LivenError("\(t.here("meld")): `meld` shades a cage into the meshes it meets, and this cage names none: give it `into`, \(ids)")
        }
        return (meld, into)
    }

    /// Refuses, when the shape is read, what a cage takes none of. Nothing where the mesh is no cage.
    static func checkCage(_ t: Table) throws {
        guard writesCage(t) else { return }
        for (keys, why) in cageRefusals {
            // A lit cage's material pattern is read in space, which a cage takes; the stripes of its tones are not.
            for key in keys where t.has(key) && !(key == "pattern" && MeshShape.writesMaterialPattern(t)) {
                throw LivenError("\(t.here(key)): a `cage` takes no `\(key)`; \(why)")
            }
        }
    }

    /// Reads a mesh's `cage`: its points, their names, its faces and its creases, and checks the arrangement they
    /// make, naming the face or edge at fault.
    static func readCage(_ t: Table) throws -> Caged {
        let shape = "`{ points = [[x, y, z], …], faces = [[a, b, c], …] }`"
        guard let values = t.values["cage"] as? [String: Any] else {
            throw LivenError("\(t.here("cage")) is the cage's points and faces, \(shape)")
        }
        let c = Table(values, path: "\(t.path).cage")
        try c.only(["points", "faces", "creases", "seams"])
        guard let rawPoints = c.values["points"] as? [Any], !rawPoints.isEmpty else {
            throw LivenError(c.has("points") ? "\(c.here("points")) is the cage's points, one or more, each `[x, y, z]` or `{ name = \"<name>\", at = [x, y, z] }`"
                                             : "\(t.here("cage")) needs `points`, the cage's points, each `[x, y, z]` or `{ name = \"<name>\", at = [x, y, z] }`")
        }
        var points: [Point3] = [], names: [String?] = []
        var lands: [[Wrapping.Source]] = [], shares: [[WrittenShare]?] = []
        var pins: [Int: SIMD2<Double>] = [:]
        for (k, v) in rawPoints.enumerated() {
            let at = "\(c.path).points[\(k)]"
            if let entry = v as? [String: Any] {
                let p = Table(entry, path: at)
                try p.only(["name", "at", "land", "shares", "chart"])
                let name = try p.string("name")
                if let name {
                    guard !name.isEmpty else { throw LivenError("\(p.here("name")) is the point's name, a word a face or a crease may name it by") }
                    if let before = names.firstIndex(of: name) {
                        throw LivenError("\(p.here("name")) is `\(name)`, which `\(c.path).points[\(before)]` is named already: a point's name names one point")
                    }
                }
                guard let xyz = try? p.numbers("at", count: [3]), xyz.allSatisfy(\.isFinite) else {
                    throw LivenError(p.has("at") ? "\(p.here("at")) is where the point stands in its part, three numbers `[x, y, z]`"
                                                 : "`\(at)` needs `at`, where the point stands in its part, three numbers `[x, y, z]`")
                }
                points.append(Point3(xyz[0], xyz[1], xyz[2]))
                names.append(name)
                lands.append(try readPointLand(p))
                shares.append(try readPointShares(p))
                if p.has("chart") {
                    guard let xy = try? p.numbers("chart", count: [2]), xy.allSatisfy(\.isFinite) else {
                        throw LivenError("\(p.here("chart")) is where the point is pinned on the cage's chart, two numbers `[x, y]` in px")
                    }
                    pins[k] = SIMD2(xy[0], xy[1])
                }
            } else {
                guard let list = v as? [Any], list.count == 3, let xyz = list.map({ Table.double($0) }) as? [Double], xyz.allSatisfy(\.isFinite) else {
                    throw LivenError("`\(at)` is a point, three numbers `[x, y, z]` in its part, or `{ name = \"<name>\", at = [x, y, z] }`")
                }
                points.append(Point3(xyz[0], xyz[1], xyz[2]))
                names.append(nil)
                lands.append([])
                shares.append(nil)
            }
        }
        /// The point a corner names: a whole number from 0, or a point's name.
        func corner(_ v: Any, at: String) throws -> Int {
            if let name = v as? String {
                guard let p = names.firstIndex(of: name) else {
                    let known = names.compactMap { $0 }
                    throw LivenError("`\(at)` names `\(name)`, which no point of the cage is named" + (known.isEmpty ? "" : "; its named points are \(known.map { "`\($0)`" }.joined(separator: ", "))"))
                }
                return p
            }
            guard let d = Table.double(v), d == d.rounded(), let p = Int(exactly: d), p >= 0, p < points.count else {
                throw LivenError("`\(at)` is a point of the cage, its place in `points` from 0 to \(points.count - 1) or its name")
            }
            return p
        }
        guard let rawFaces = c.values["faces"] as? [Any], !rawFaces.isEmpty else {
            throw LivenError(c.has("faces") ? "\(c.here("faces")) is the cage's faces, one or more, each three or more points, counter-clockwise seen from outside"
                                            : "\(t.here("cage")) needs `faces`, the cage's faces, each three or more points, counter-clockwise seen from outside")
        }
        let faces = try rawFaces.enumerated().map { f, v -> [Int] in
            let at = "\(c.path).faces[\(f)]"
            guard let list = v as? [Any] else { throw LivenError("`\(at)` is a face, three or more points counter-clockwise seen from outside") }
            return try list.enumerated().map { k, w in try corner(w, at: "\(at)[\(k)]") }
        }
        var creases: [Cage.Edge] = []
        if c.has("creases") {
            guard let rawCreases = c.values["creases"] as? [Any] else {
                throw LivenError("\(c.here("creases")) is the edges kept sharp, each a pair of points `[a, b]`")
            }
            creases = try rawCreases.enumerated().map { e, v -> Cage.Edge in
                let at = "\(c.path).creases[\(e)]"
                guard let pair = v as? [Any], pair.count == 2 else { throw LivenError("`\(at)` is an edge kept sharp, a pair of points `[a, b]`") }
                return Cage.Edge(try corner(pair[0], at: "\(at)[0]"), try corner(pair[1], at: "\(at)[1]"))
            }
        }
        var seams: [Cage.Edge] = []
        if c.has("seams") {
            guard let rawSeams = c.values["seams"] as? [Any] else {
                throw LivenError("\(c.here("seams")) is the edges the cage's chart is cut along, each a pair of points `[a, b]`")
            }
            seams = try rawSeams.enumerated().map { e, v -> Cage.Edge in
                let at = "\(c.path).seams[\(e)]"
                guard let pair = v as? [Any], pair.count == 2 else { throw LivenError("`\(at)` is an edge the chart is cut along, a pair of points `[a, b]`") }
                return Cage.Edge(try corner(pair[0], at: "\(at)[0]"), try corner(pair[1], at: "\(at)[1]"))
            }
        }
        let cage: Cage
        do {
            cage = try Cage(points: points, faces: faces, creases: creases)
        } catch {
            throw LivenError("\(t.here("cage")): \(error)" + Self.namesNote(names))
        }
        let name = { (p: Int) in names[p].map { "`\($0)`" } ?? "point \(p)" }
        for (e, seam) in seams.enumerated() where cage.arrangement.edge(seam.a, seam.b) == nil {
            throw LivenError("`\(c.path).seams[\(e)]` runs from \(name(seam.a)) to \(name(seam.b)), which is no edge of the cage's faces: a seam cuts the chart along an edge")
        }
        if let twice = seams.enumerated().first(where: { k, s in seams[..<k].contains(s) }) {
            throw LivenError("`\(c.path).seams[\(twice.offset)]` cuts the edge from \(name(twice.element.a)) to \(name(twice.element.b)) again: an edge is a seam once")
        }
        return Caged(cage: cage, names: names, lands: lands, shares: shares, seams: seams, pins: pins,
                     charted: c.has("seams") || !pins.isEmpty)
    }

    /// A cage point's `land`, `[{ mesh = "<id>", depth = <px> }, …]`: the meshes of its member it is set down on, each
    /// with how far it stands off that mesh's surface. None where it writes no `land`.
    static func readPointLand(_ p: Table) throws -> [Wrapping.Source] {
        guard p.has("land") else { return [] }
        let entry = "`{ mesh = \"<id>\", depth = <px> }`"
        guard let raw = p.values["land"] as? [Any], !raw.isEmpty else {
            throw LivenError("\(p.here("land")) is the meshes the point is set down on, one or more \(entry)")
        }
        return try raw.enumerated().map { j, v -> Wrapping.Source in
            let at = "\(p.path).land[\(j)]"
            guard let values = v as? [String: Any] else { throw LivenError("`\(at)` is a mesh the point is set down on, \(entry)") }
            let s = Table(values, path: at)
            try s.only(["mesh", "depth"])
            let mesh = try s.require("mesh", try s.string("mesh"))
            let depth = try s.require("depth", try s.number("depth"))
            guard depth >= 0, depth.isFinite else {
                throw LivenError("\(s.here("depth")) is how far, px, the point stands off `\(mesh)` square to its surface, 0 or more")
            }
            return Wrapping.Source(mesh: mesh, depth: depth)
        }
    }

    /// A cage point's `shares`, `{ <part> = <share>, … }`: the parts of its member it goes with and how much of it
    /// each takes, each more than 0 and at most 1 and together at most 1, the rest going with the mesh's own part.
    /// Nil where it writes none.
    static func readPointShares(_ p: Table) throws -> [WrittenShare]? {
        guard p.has("shares") else { return nil }
        let what = "the parts the point goes with and how much of it each takes, `{ <part> = <share>, … }`, each more than 0 and at most 1 and together at most 1"
        guard let raw = p.values["shares"] as? [String: Any], !raw.isEmpty else { throw LivenError("\(p.here("shares")) is \(what)") }
        let out = try raw.keys.sorted().map { part -> WrittenShare in
            guard let share = Table.double(raw[part]!), share > 0, share <= 1 else {
                throw LivenError("`\(p.path).shares.\(part)` is how much of the point goes with `\(part)`, more than 0 and at most 1")
            }
            return WrittenShare(part: part, share: share)
        }
        let total = out.reduce(0) { $0 + $1.share }
        guard total <= 1 + 1e-9 else {
            throw LivenError("\(p.here("shares")) adds to \(CastMembers.written(total)): a point's shares together are at most 1, the rest of it going with its mesh's own part")
        }
        return out
    }

    /// Where a cage names its points, the names by number, so a refusal that counts its points can be read.
    private static func namesNote(_ names: [String?]) -> String {
        let named = names.enumerated().compactMap { k, n in n.map { "\(k) `\($0)`" } }
        return named.isEmpty ? "" : " (its named points: \(named.joined(separator: ", ")))"
    }

    /// The height a cage stands at rest, the measure its material's `give` is a share of: its points' widest extent.
    static func cageGirth(_ cage: Cage) -> Double {
        guard let first = cage.points.first?.vector else { return 0 }
        var lo = first, hi = first
        for p in cage.points { lo = simd_min(lo, p.vector); hi = simd_max(hi, p.vector) }
        return (hi - lo).max()
    }
}
