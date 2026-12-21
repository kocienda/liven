import Foundation
import LivenEngine

/// A route: a path a use of a member in depth rides by one number, drawn nowhere. Its `through` points are three
/// numbers each, in the world (a movie's own: x right, y up and z toward the viewer, px, the frame on z = 0) or, for
/// a route in a cast member's file, in that member's space, y up, carried into the world through its use at rest.
/// `radius` rounds each inner corner into an arc (`Route` in the engine).
struct RouteShape: Shape {
    let through: [Point3]
    let radius: Double

    init(_ t: Table, _ env: Env) throws {
        guard let raw = t.values["through"] as? [Any], raw.count >= 2 else {
            throw LivenError(t.has("through") ? "\(t.here("through")) is two or more points of three numbers, `[[x, y, z], …]`" : "`\(t.path)` needs `through`, two or more points of three numbers, `[[x, y, z], …]`")
        }
        through = try raw.enumerated().map { k, v in
            guard let p = v as? [Any], p.count == 3, let n = p.map({ ($0 as? Double) ?? ($0 as? Int).map(Double.init) }) as? [Double], n.allSatisfy(\.isFinite) else {
                throw LivenError("`\(t.path).through[\(k)]` is a point of three numbers, `[x, y, z]`")
            }
            return Point3(n[0], n[1], n[2])
        }
        radius = try t.number("radius") ?? 0
        guard radius >= 0, radius.isFinite else { throw LivenError("\(t.here("radius")) rounds each corner of the route, px, 0 or more") }
        guard Route(through: through, radius: radius) != nil else {
            throw LivenError("\(t.here("through")) has fewer than two distinct points: a route goes somewhere")
        }
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] { [] }
}

extension Scene {
    /// What a use of a member in depth rides: the route its `route` names, by that name, and how far ahead along it
    /// its heading is read (`ahead`, px).
    struct RouteRide {
        var name: String
        var route: Route
        var ahead: Double
    }

    /// The keys of a use that ride a route, each refused on any other group.
    static let rideKeys = ["route", "travel", "ahead"]

    /// The heading of `route` at `d`: degrees about y, 0 toward +z and 90 toward +x.
    static func heading(of route: Route, at d: Double) -> Double {
        let w = route.direction(at: d)
        return atan2(w.x, w.z) * 180 / .pi
    }

    /// The root of a use that rides a route at `travel`: on the route's point there, turned about y to head along it
    /// at `travel + ahead`, at its drawn scale `k`, then turned by its own turn.
    static func rideRoot(_ ride: RouteRide, travel: Double, scale k: Double, turn: Turn3) -> Transform3 {
        let p = ride.route.point(at: travel)
        let h = heading(of: ride.route, at: travel + ride.ahead) * .pi / 180
        return .move(Direction3(p.x, p.y, p.z)) * .turn(.y(h)) * .scale(k, k, k) * .turn(turn)
    }

    /// The group of the use that rides a route a formula of a thing in `parent` belongs to: `parent` or the nearest
    /// group above it that rides one.
    func ridingUse(above parent: Int?) -> Int? {
        var up = parent, steps = 0
        while let g = up, steps <= groups.count {
            if groupAt(g).pointee.route != nil { return g }
            up = groupAt(g).pointee.parent
            steps += 1
        }
        return nil
    }

    /// The route a route reader of a thing in the group `parent` reads, as `readRoute` finds it: the one its `name`
    /// names, scoped first within the use it rides with, or with no name that use's own; what a flat routine's route
    /// read resolves before the run (`Bingo.Compiled.routeRead`).
    func resolvedRoute(_ r: Bingo.Read, parent: Int?) throws -> Route {
        try routeRead(r, use: ridingUse(above: parent))
    }

    private func routeRead(_ r: Bingo.Read, use: Int?) throws -> Route {
        let what = r.what == Bingo.Compiled.routeRead ? "route_at" : r.what
        if r.name.isEmpty {
            guard let u = use, let ride = groupAt(u).pointee.route else {
                throw Bingo.Failure(offset: r.offset, expected: "`\(what)(d)` reads the route of the use a thing is in, and this one is in no use that writes `route`; name a route, `\(what)('<id>', d)`")
            }
            return ride.route
        }
        let scoped = use.map { CastMembers.scoped(r.name, in: groupAt($0).pointee.name) }
        guard let found = scoped.flatMap({ routes[$0] }) ?? routes[r.name] else {
            throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` is no route's `id`" + (routes.isEmpty ? "" : " (there are: \(routes.keys.sorted().joined(separator: ", ")))"))
        }
        return found
    }

    /// What `travel`, `route_at` and `route_heading` read for a formula of a thing in `parent` at `t`: the travel of
    /// the use it rides with this frame, and a point and a heading of its route or of the route a name gives.
    func readRoute(_ r: Bingo.Read, parent: Int?, at t: Double) throws -> Bingo.Value {
        let use = ridingUse(above: parent)
        if r.what == "travel" {
            guard let u = use, let (p, _) = pose(groupAt(u), t) else {
                throw Bingo.Failure(offset: r.offset, expected: "`travel` is the travel of the use on a route a thing is in, and this one is in no use that writes `route`")
            }
            return .number(p.travel)
        }
        let route = try routeRead(r, use: use)
        let d = r.share ?? 0
        if r.what == "route_heading" { return .number(Scene.heading(of: route, at: d)) }
        let p = route.point(at: d)
        return .point3(p.x, p.y, p.z)
    }
}
