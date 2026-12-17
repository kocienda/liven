import Foundation
import LivenEngine
import simd

/// Where art over a cage is laid: a place on the cage's chart in px, or one of its points by name, which stands where
/// the chart puts that point.
enum ChartAddress: Equatable {
    case place(SIMD2<Double>)
    case point(Int)
}

extension Scene {
    /// The `address` of a mark over the cage `caged`: `[x, y]`, a place on its chart in px, or the name of one of its
    /// points.
    static func chartAddress(_ t: Table, _ caged: MeshShape.Caged) throws -> ChartAddress {
        let what = "a place on the cage's chart, `[x, y]` in px, or the name of one of its points"
        guard t.has("address") else {
            throw LivenError("`\(t.path)` lies on a cage: give it `address`, \(what)")
        }
        if let name = t.values["address"] as? String {
            guard let k = caged.names.firstIndex(where: { $0 == name }) else {
                throw LivenError("\(t.here("address")) names `\(name)`, which is no point of the cage: an address is \(what)")
            }
            return .point(k)
        }
        guard let a = try? t.numbers("address", count: [2]), a.allSatisfy(\.isFinite) else {
            throw LivenError("\(t.here("address")) is \(what)")
        }
        return .place(SIMD2(a[0], a[1]))
    }

    /// Each mark over a cage, and each mesh grown from one, checked against the cage's chart once it is made: an
    /// address that names a point a seam runs through, which has a place on each side of the seam, or a place that
    /// falls on no face of the chart, is refused by name. A cage not yet made is checked when it is.
    static func checkChartArt(actors: [Actor], places: [Int: FormPlace], out: [Int: Rooted], table: (Int) -> Table) throws {
        for n in places.keys.sorted() {
            guard let address = places[n]?.chart, let over = places[n]?.over ?? places[n]?.root, let made = out[over]?.cage, let chart = made.chart,
                  let caged = (actors[over].shape as? MeshShape)?.cage else { continue }
            let t = table(n)
            let what = places[n]?.over != nil ? "a mark lies about a place on the chart" : "a mesh grows from a place on the chart"
            switch address {
            case .point(let k):
                if chart.place(ofPoint: k) == nil {
                    throw LivenError("\(t.here("address")) names `\(caged.names[k] ?? "")`, a point a seam runs through, which has a place on each side of the seam: give a place `[x, y]` on the chart")
                }
            case .place(let q):
                if !chart.holds(q) {
                    throw LivenError("\(t.here("address")), `[\(q.x), \(q.y)]`, falls on no face of the cage's chart: \(what)")
                }
            }
            // A mesh grown from a place the control cage's chart holds can still find no surface there: a border's
            // smoothed surface stands inside its cage, so the chart's edge does too. Art there is cut at the edge; a
            // mesh would be left out, so it is refused.
            if places[n]?.root == over, out[n] == nil {
                throw LivenError("\(t.here("address")) lies on the cage's chart past the edge of its smoothed surface, which stands inside the cage at a border or a seam: a mesh grows from a place on the surface, so move it in from the edge")
            }
        }
    }

    /// The drawn step a lock's root on a cage is read at: the surface smoothed until it stands within a quarter px of
    /// its limit drawn at eight times the cage's own size, so the foot sits on the surface as it is drawn at any size
    /// a member is commonly drawn at, and a cage whose points move is smoothed for the ride no finer than that.
    static let cageRootStep = 8

    /// The chart place lock `n` grows from on the cage `made`, and the frame there on the cage's surface at its points
    /// `points`, or as they rest where nil (`ChartLocator.frame(at:)`), with the triangle and shares the place falls
    /// at. Nil off the chart, on a seam point, or for a cage with no chart.
    static func cageRoot(_ n: Int, made: CageMade, places: [Int: FormPlace], points: [Point3]? = nil)
        -> (place: SIMD2<Double>, frame: Transform3, locator: ChartLocator, triangle: Int, weights: SIMD3<Double>)? {
        guard let address = places[n]?.chart, let chart = made.chart else { return nil }
        let q: SIMD2<Double>
        switch address {
        case .place(let p): q = p
        case .point(let k):
            guard let p = chart.place(ofPoint: k) else { return nil }
            q = p
        }
        guard let locator = made.mesh(step: cageRootStep, points: points).chartLocator, let found = locator.frame(at: q) else { return nil }
        return (q, found.frame, locator, found.triangle, found.weights)
    }

    /// How lock `n`, grown from cage `host` (`rootedMeshes[host]`), rides it at `t` in `pose`: carried from its frame
    /// at rest to its frame on the surface as the cage's points stand now, where `frame.points` moves them, and then
    /// by the cage's carriers blended by the shares at its place, its foot carried exactly where the surface carries
    /// it. Nil where it stands as it rests.
    func cageRide(_ n: Int, host: Int, rooted: Rooted, pose: SkeletonPose, at t: Double?) -> Transform3? {
        guard let made = rooted.cage, let rest = Scene.cageRoot(n, made: made, places: formPlaces) else { return nil }
        var ride: Transform3? = nil
        var foot = rest.frame.moved(.origin)
        if let t, let (p, _) = framePose(actors[host], t), let points = framedCagePoints(host, p),
           let now = Scene.cageRoot(n, made: made, places: formPlaces, points: points), let back = rest.frame.inverse {
            ride = now.frame * back
            foot = now.frame.moved(.origin)
        }
        if rooted.carried != nil, let bones = Scene.surfaceBones(rooted, pose: pose),
           let shares = rest.locator.carried(triangle: rest.triangle, weights: rest.weights) {
            let place = bones.place(at: 0, shares: shares, foot: foot)
            let carry = Transform3(turn: place.turn, move: place.move)
            ride = ride.map { carry * $0 } ?? carry
        }
        return ride
    }

    /// The chart place art `n` over cage `over` is laid about; nil while the cage is not made.
    func chartPlace(of n: Int, over: Int) -> SIMD2<Double>? {
        guard let address = formPlaces[n]?.chart, let chart = rootedMeshes[over]?.cage?.chart else { return nil }
        switch address {
        case .place(let q): return q
        case .point(let k): return chart.place(ofPoint: k)
        }
    }

    /// Mark `n` laid on cage `over` as flat art about its chart address, as it is drawn at `t`: its outline in chart px
    /// as its pose places it, filled, cut fine and lifted onto the cage's surface as drawn at its step through the
    /// chart (`SurfaceArt.lift(triangles:chart:…)`), so it turns, narrows and hides with the surface, and where the
    /// cage's points move, moves with them. Art past the chart's edge is not drawn.
    func cageArtDrawn(_ n: Int, over: Int, mesh: MeshShape, form: FormDrawn, at t: Double, lens: FormLens) -> FormDrawn? {
        guard let solid = form.solid, let surface = form.surface, let (own, _) = self.pose(actors[n], t),
              let outlined = framedShape(actors[n], own) as? Outlined, let flat = meshArtOutline(n, at: t),
              let place = chartPlace(of: n, over: over), let made = rootedMeshes[over]?.cage else { return nil }
        // The surface as drawn: at rest, the cage's own at its step, which the cache hands out as one surface, so the
        // art on it is kept; blended between its shapes, placed by their amounts now; smoothed again from moving
        // points, as smoothed.
        let rest = made.mesh(step: surface.step)
        var host = rest
        var still = true
        if let morph = surface.morph, surface.amounts.contains(where: { $0 != 0 }) {
            host = SurfaceMesh(positions: morph.positions(amounts: surface.amounts), normals: morph.normals(amounts: surface.amounts),
                               indices: surface.mesh.indices, carried: surface.mesh.carried, lay: surface.mesh.lay)
            still = false
        } else if surface.morph == nil, surface.mesh !== rest, surface.mesh.positions != rest.positions {
            host = surface.mesh
            still = false
        }
        guard host.chartLocator != nil else { return nil }
        let keep = still && meshArtRests(n, at: t)
        let tolerance = 0.25 / Double(surface.step)
        return artDrawn(n, mesh: mesh, form: form, paint: outlined.paint, flat: flat, solid: solid, surface: surface, lens: lens) {
            SurfaceCache.shared.chartArt(triangles: $0, on: host, at: place, tolerance: tolerance, keep: keep)!
        }
    }
}
