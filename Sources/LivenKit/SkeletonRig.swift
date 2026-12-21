import Foundation
import LivenEngine
import simd

/// A member in depth: a cast member whose parts give their `joint` three numbers, `[x, y, z]` in its own space,
/// right-handed with y up and z toward the viewer, px at the height it is drawn at. Its parts are the joints of a
/// skeleton (`Skeleton` in the engine), each turned by its `turn`, and the scene works every joint out in the world
/// once a pass from the use's root (`Scene.skeleton(of:at:)`).
///
/// For the flat machinery each part is a group standing at its use's origin that moves nothing: its `tilt` is read
/// as a turn about z, after its `turn`, and its place, scale and skew are not its to give. A member whose joints give
/// two numbers is flat and reads none of this.
extension CastMembers {
    /// One use of a member in depth, as the expansion leaves it for the scene.
    struct UseSkeleton {
        struct Part: Equatable {
            /// The member's own name of the part.
            var name: String
            /// The part's group, `<use>/<part>`.
            var group: String
            /// The part it hangs from, by place in `parts`; nil for one that hangs from the use's root.
            var parent: Int?
            /// Its joint less its parent's, or less the member's origin, in the member's space.
            var offset: [Double]
        }

        /// The use's group.
        var use: String
        var castMember: String
        /// Its parts, each after the part it hangs from.
        var parts: [Part]
        /// Its reaches and its looks, each in name order (`[reach.<name>]`, `[look.<name>]`).
        var reaches: [Reach] = []
        var looks: [Look] = []

        /// A place a reach or a look aims at: three numbers as written, or a formula worked out in each frame.
        enum Aim {
            case fixed(Point3)
            case formula(Bingo.Kept)
        }

        /// How far a reach or a look replaces its parts' own turns: a number as written, or a formula.
        enum Amount {
            case fixed(Double)
            case formula(Bingo.Kept)
        }

        /// Two bones turned so the end of the second lands on a target (`Reach.solve`).
        struct Reach {
            var name: String
            /// Where the file writes it, `cast member arm: reach.grab`, for a refusal.
            var path: String
            /// The upper part, the lower and the end, by place in `parts`.
            var upper: Int
            var lower: Int
            var end: Int
            var target: Aim
            /// Whether the target is in the world; else in the member's own space, carried by the root.
            var world: Bool
            /// The way the middle joint bends, in the upper part's parent's axes.
            var bend: Direction3
            var amount: Amount
        }

        /// A part turned so one of its own axes points at a place (`Look.turn`).
        struct Look {
            var name: String
            var path: String
            /// The part, by place in `parts`.
            var part: Int
            var toward: Aim
            var world: Bool
            var forward: Direction3
            var up: Direction3
            var amount: Amount
            /// The most it turns the part from its own pose, in radians.
            var limit: Double
        }

        /// Every formula its reaches and looks hold.
        var formulas: [(owner: String, kept: Bingo.Kept)] {
            var out: [(owner: String, kept: Bingo.Kept)] = []
            func add(_ owner: String, _ aim: Aim, _ amount: Amount) {
                if case .formula(let k) = aim { out.append((owner, k)) }
                if case .formula(let k) = amount { out.append((owner, k)) }
            }
            for r in reaches { add("the reach `\(r.name)`", r.target, r.amount) }
            for l in looks { add("the look `\(l.name)`", l.toward, l.amount) }
            return out
        }
    }

    /// The keys a part of a member in depth may not give: its joint places it, and the skeleton turns it.
    static let depthPartRefused = ["scale", "skew"]

    /// The skeleton of a use whose member's parts give three-number joints, nil for a flat member. Every part must
    /// then give three, each part of the other kind refused by name, and none may give `scale` or `skew`.
    /// `parts` are the parts the use keeps, with their worked-out tables; `joints` each part's joint by name.
    static func skeleton(of parts: [(part: Part, values: [String: Any])], joints: [String: [Double]],
                         use: String, castMember: String) throws -> UseSkeleton? {
        guard parts.contains(where: { joints[$0.part.name]?.count == 3 }) else { return nil }
        for (p, values) in parts {
            guard values["joint"] != nil, joints[p.name]?.count == 3 else {
                throw LivenError("`\(p.table.path).joint`: the cast member `\(castMember)` is in depth, its parts' joints three numbers `[x, y, z]`, and `\(p.name)` gives \(values["joint"] == nil ? "none" : "two")")
            }
            for k in depthPartRefused where values[k] != nil || (values["frame"] as? [String: Any])?[k] != nil {
                throw LivenError("`\(p.table.path).\(k)`: a part of a member in depth stands at its joint and is turned by `turn`; it takes no `\(k)`")
            }
        }
        // Parents first: each part once every part above it is placed.
        var ordered: [Part] = []
        var placed: [String: Int] = [:]
        var waiting = parts.map(\.part)
        while !waiting.isEmpty {
            let before = waiting.count
            waiting.removeAll { p in
                if let up = p.parent, placed[up] == nil { return false }
                placed[p.name] = ordered.count
                ordered.append(p)
                return true
            }
            if waiting.count == before { break }
        }
        let out = ordered.map { p -> UseSkeleton.Part in
            let j = joints[p.name]!
            let up = p.parent.flatMap { joints[$0] } ?? [0, 0, 0]
            return UseSkeleton.Part(name: p.name, group: scoped(p.name, in: use), parent: p.parent.flatMap { placed[$0] },
                                    offset: [j[0] - up[0], j[1] - up[1], j[2] - up[2]])
        }
        return UseSkeleton(use: use, castMember: castMember, parts: out)
    }
}

extension CastMembers {
    /// What a `[reach.<name>]` may say, and what its `frame` may.
    static let reachKeys = ["amount", "bend", "bones", "frame", "space", "target"]
    static let reachFrameKeys = ["amount", "target"]
    /// What a `[look.<name>]` may say, and what its `frame` may.
    static let lookKeys = ["amount", "forward", "frame", "limit", "part", "space", "toward", "up"]
    static let lookFrameKeys = ["amount", "toward"]

    /// A member's `[reach.<name>]` and `[look.<name>]` tables, each filled for the use and its `frame` formulas kept,
    /// read onto `skeleton`. A part one of them turns is turned by no other, and a member that is flat has neither.
    static func aims(reaches: [(name: String, path: String, values: [String: Any])],
                     looks: [(name: String, path: String, values: [String: Any])],
                     into skeleton: inout UseSkeleton?, castMember: String) throws {
        guard !reaches.isEmpty || !looks.isEmpty else { return }
        guard var s = skeleton else {
            let first = reaches.first?.path ?? looks.first!.path
            throw LivenError("`\(first)`: a reach or a look turns the parts of a member in depth, and the parts of the cast member `\(castMember)` give two-number joints")
        }
        let names = s.parts.map(\.name)
        func part(_ name: String, at here: String) throws -> Int {
            guard let i = names.firstIndex(of: name) else {
                throw LivenError("\(here) names `\(name)`, which is no part of the cast member `\(castMember)` (its parts: \(names.joined(separator: ", ")))")
            }
            return i
        }
        func three(_ t: Table, _ key: String) throws -> Direction3? {
            guard t.has(key) else { return nil }
            guard let d = try? t.numbers(key, count: [3]), d.allSatisfy(\.isFinite) else {
                throw LivenError("\(t.here(key)) is three numbers, `[x, y, z]`")
            }
            return Direction3(d[0], d[1], d[2])
        }
        func world(_ t: Table) throws -> Bool {
            guard let space = try t.string("space") else { return false }
            guard ["member", "world"].contains(space) else {
                throw LivenError("\(t.here("space")) is `member`, the cast member's own space, or `world`")
            }
            return space == "world"
        }
        func frame(_ t: Table, allowed: [String]) throws -> [String: Bingo.Kept] {
            guard let raw = t.values["frame"] else { return [:] }
            guard let d = raw as? [String: Any] else { throw LivenError("\(t.here("frame")) is a table of formulas") }
            var out: [String: Bingo.Kept] = [:]
            for (k, v) in d {
                guard allowed.contains(k) else {
                    throw LivenError("`\(t.path).frame.\(k)` is not a formula here (it takes: \(allowed.joined(separator: ", ")))")
                }
                guard let kept = (v as? [Any])?.last as? Bingo.Kept ?? v as? Bingo.Kept else {
                    throw LivenError("`\(t.path).frame.\(k)` is a formula, written `= …`, worked out in each frame")
                }
                out[k] = kept
            }
            return out
        }
        func aim(_ t: Table, _ key: String, _ formulas: [String: Bingo.Kept]) throws -> UseSkeleton.Aim {
            if let kept = formulas[key] {
                if t.has(key) { throw LivenError("\(t.here(key)) stands beside `frame.\(key)`, which gives it in each frame") }
                return .formula(kept)
            }
            guard let d = try three(t, key) else {
                throw LivenError("`\(t.path)` needs `\(key)`, three numbers, or `frame.\(key)`, a formula giving three")
            }
            return .fixed(Point3(d.x, d.y, d.z))
        }
        func amount(_ t: Table, _ formulas: [String: Bingo.Kept]) throws -> UseSkeleton.Amount {
            if let kept = formulas["amount"] {
                if t.has("amount") { throw LivenError("\(t.here("amount")) stands beside `frame.amount`, which gives it in each frame") }
                return .formula(kept)
            }
            guard t.has("amount") else { return .fixed(1) }
            guard let a = (try? t.number("amount")) ?? nil, (0...1).contains(a) else {
                throw LivenError("\(t.here("amount")) is how far it replaces the parts' own turns, from 0 to 1")
            }
            return .fixed(a)
        }
        // Each part a reach or a look turns, and which turns it.
        var turnedBy: [Int: String] = [:]
        func claim(_ p: Int, _ owner: String, at here: String) throws {
            if let other = turnedBy[p] {
                throw LivenError("\(here): `\(names[p])` is turned by \(other) and by \(owner); a part is turned by one reach or look")
            }
            turnedBy[p] = owner
        }
        for (name, path, values) in reaches {
            let t = Table(values, path: path)
            guard isRigName(name) else { throw LivenError("`\(path)`: a reach's name is lowercase letters, digits and hyphens, starting with a letter") }
            try t.only(reachKeys)
            guard let bones = t.values["bones"] as? [Any], bones.count == 3, let written = bones as? [String] else {
                throw LivenError("\(t.has("bones") ? t.here("bones") + " is" : "`\(path)` needs `bones`,") three parts' names, each `in` the one before: the upper, the lower and the end")
            }
            let b = try written.map { try part($0, at: t.here("bones")) }
            for k in 1..<3 where s.parts[b[k]].parent != b[k - 1] {
                throw LivenError("\(t.here("bones")): `\(written[k])` is not `in` `\(written[k - 1])`; each bone is in the one before")
            }
            let formulas = try frame(t, allowed: reachFrameKeys)
            let reach = UseSkeleton.Reach(name: name, path: path, upper: b[0], lower: b[1], end: b[2],
                                          target: try aim(t, "target", formulas), world: try world(t),
                                          bend: try three(t, "bend") ?? .near, amount: try amount(t, formulas))
            if reach.bend.unit == nil { throw LivenError("\(t.here("bend")) is a way, three numbers not all 0") }
            try claim(b[0], "the reach `\(name)`", at: t.here("bones"))
            try claim(b[1], "the reach `\(name)`", at: t.here("bones"))
            s.reaches.append(reach)
        }
        for (name, path, values) in looks {
            let t = Table(values, path: path)
            guard isRigName(name) else { throw LivenError("`\(path)`: a look's name is lowercase letters, digits and hyphens, starting with a letter") }
            try t.only(lookKeys)
            guard let written = try t.string("part") else { throw LivenError("`\(path)` needs `part`, the part it turns") }
            let p = try part(written, at: t.here("part"))
            let formulas = try frame(t, allowed: lookFrameKeys)
            let forward = try three(t, "forward") ?? .near
            let up = try three(t, "up") ?? .up
            guard forward.unit != nil else { throw LivenError("\(t.here("forward")) is a way, three numbers not all 0") }
            guard up.unit != nil else { throw LivenError("\(t.here("up")) is a way, three numbers not all 0") }
            let limit = try t.number("limit") ?? 180
            guard (0...180).contains(limit) else {
                throw LivenError("\(t.here("limit")) is the most degrees the look turns the part from its own pose, from 0 to 180")
            }
            try claim(p, "the look `\(name)`", at: t.here("part"))
            s.looks.append(UseSkeleton.Look(name: name, path: path, part: p, toward: try aim(t, "toward", formulas), world: try world(t),
                                            forward: forward, up: up, amount: try amount(t, formulas), limit: limit * .pi / 180))
        }
        skeleton = s
    }
}

extension Scene {
    /// A turn as a member writes it, `[x, y, z]` degrees about its own x, then y, then z, each positive
    /// counter-clockwise seen from its axis's tip.
    static func turn(degrees d: [Double]) -> Turn3 {
        let r = Double.pi / 180
        return Turn3.z(d[2] * r) * Turn3.y(d[1] * r) * Turn3.x(d[0] * r)
    }

    /// A turn written back as degrees about x, then y, then z: one of the angles that give it, y held to ±90.
    static func degrees(of turn: Turn3) -> [Double] {
        // Read off the turn's matrix, `Rz · Ry · Rx`: its bottom row gives y, and x and z come from the row and
        // column beside it, except where y is a quarter either way and x and z turn about one axis, where x is 0.
        let m = simd_double3x3(turn.quaternion)
        let r = { (row: Int, col: Int) in m[col][row] }
        let ay = asin(max(-1, min(1, -r(2, 0))))
        let ax: Double, az: Double
        if (r(0, 0) * r(0, 0) + r(1, 0) * r(1, 0)).squareRoot() > 1e-7 {
            ax = atan2(r(2, 1), r(2, 2))
            az = atan2(r(1, 0), r(0, 0))
        } else {
            ax = 0
            az = atan2(-r(0, 1), r(1, 1))
        }
        let d = 180 / Double.pi
        return [ax * d, ay * d, az * d]
    }

    /// A table's `turn`, three numbers of degrees; nil where it gives none.
    static func readTurn(_ t: Table) throws -> Turn3? {
        guard t.has("turn") else { return nil }
        guard let d = try t.numbers("turn", count: [3]) else { return nil }
        guard d.allSatisfy(\.isFinite) else { throw LivenError("\(t.here("turn")) is three numbers of degrees, `[x, y, z]`") }
        return turn(degrees: d)
    }

    /// One use of a member in depth as the scene keeps it: its group, its parts' groups and its skeleton.
    struct UseRig {
        var use: Int
        /// The use's name, its group's, which a refusal names it by.
        var name = ""
        /// Each part's group index, beside the skeleton's joints.
        var parts: [Int]
        /// Each part's own name in its cast member, beside `parts`.
        var names: [String] = []
        var skeleton: Skeleton
        /// For a use held in a part of another use in depth: that use's group and the part's group, whose world it
        /// stands at.
        var holder: (use: Int, part: Int)? = nil
        /// For a held use: where it stands in its holder's part at rest, by its group as written, `move(x, -y, 0) *
        /// scale(w, h, w) * turn`, as `workedSkeleton` roots it; and whether that scale is one across and down.
        var heldRoot = Transform3.identity
        var heldUniform = true
        /// Its reaches and looks, each in name order, their parts by place in `parts`.
        var reaches: [CastMembers.UseSkeleton.Reach] = []
        var looks: [CastMembers.UseSkeleton.Look] = []
        /// Every formula the two hold, with what holds it.
        var formulas: [(owner: String, kept: Bingo.Kept)] = []

        /// The parts a reach or look turns, and every part below one: the joints it moves.
        func moved(from top: Int) -> [Int] {
            var out = [top]
            for j in skeleton.joints.indices where j > top {
                if let p = skeleton.joints[j].parent, out.contains(p) { out.append(j) }
            }
            return out
        }
    }

    /// Every joint of one use in depth in the world at a moment.
    struct SkeletonPose {
        /// Each part's world, beside `UseRig.parts`.
        var worlds: [Transform3]
        var parts: [Int]
        /// The use's root: its member's origin in the world, scaled to the height it is drawn at.
        var root: Transform3

        /// The world of the part whose group is `group`; nil for a group of none of its parts.
        func world(ofGroup group: Int) -> Transform3? { parts.firstIndex(of: group).map { worlds[$0] } }
    }

    /// The scene's uses in depth, by group index, from what the expansion kept; with `linking`, each reach's and
    /// look's formula given its routine in its program's flat form, as a `frame` formula is (`Bingo.Compiled.link`).
    static func useRigs(_ skeletons: [String: CastMembers.UseSkeleton], groupIndex: [String: Int], groups: [Actor], linking: Bool = false) -> [Int: UseRig] {
        var out: [Int: UseRig] = [:]
        for (use, s) in skeletons {
            guard let u = groupIndex[use] else { continue }
            let indices = s.parts.map { groupIndex[$0.group] }
            guard !indices.contains(nil), let skeleton = Skeleton(joints: s.parts.map {
                Skeleton.Joint(parent: $0.parent, offset: Direction3($0.offset[0], $0.offset[1], $0.offset[2]))
            }) else { continue }
            out[u] = UseRig(use: u, parts: indices.map { $0! }, skeleton: skeleton)
            out[u]?.name = use
            out[u]?.names = s.parts.map(\.name)
            out[u]?.reaches = !linking ? s.reaches : s.reaches.map { r in
                var r = r
                r.target = linked(r.target)
                r.amount = linked(r.amount)
                return r
            }
            out[u]?.looks = !linking ? s.looks : s.looks.map { l in
                var l = l
                l.toward = linked(l.toward)
                l.amount = linked(l.amount)
                return l
            }
            out[u]?.formulas = s.formulas
        }
        // A use held in a part of a use in depth stands at that part's world.
        let partOf = out.values.reduce(into: [Int: Int]()) { m, r in for p in r.parts { m[p] = r.use } }
        for u in out.keys {
            guard let p = groups[u].parent, let holder = partOf[p] else { continue }
            out[u]?.holder = (holder, p)
            let g = groups[u]
            out[u]?.heldRoot = .move(Direction3(g.x, -g.y, 0)) * .scale(g.w, g.h, g.w) * .turn(g.turn)
            out[u]?.heldUniform = g.w == g.h
        }
        return out
    }

    /// A reach's or a look's formula given its flat routine; one that reads `pose` or `place`, which a reach's has
    /// none of and the tree refuses, is left on the tree.
    private static func linked(_ kept: Bingo.Kept) -> Bingo.Kept {
        guard !kept.readsPose, !kept.readsPlace else { return kept }
        var kept = kept
        kept.flat = Bingo.Compiled.link(for: kept)
        return kept
    }

    private static func linked(_ aim: CastMembers.UseSkeleton.Aim) -> CastMembers.UseSkeleton.Aim {
        guard case .formula(let kept) = aim else { return aim }
        return .formula(linked(kept))
    }

    private static func linked(_ amount: CastMembers.UseSkeleton.Amount) -> CastMembers.UseSkeleton.Amount {
        guard case .formula(let kept) = amount else { return amount }
        return .formula(linked(kept))
    }

    /// The flat uses held in a part of a use in depth, by group index, each with that use and the part's group. A
    /// held use that is itself in depth is not one: its skeleton stands at the part (`UseRig.holder`).
    static func heldFlat(useRigs: [Int: UseRig], held: Set<Int>, groups: [Actor]) -> [Int: (use: Int, part: Int)] {
        let partOf = useRigs.values.reduce(into: [Int: Int]()) { m, r in for p in r.parts { m[p] = r.use } }
        var out: [Int: (use: Int, part: Int)] = [:]
        for g in held where useRigs[g] == nil {
            guard let p = groups[g].parent, let use = partOf[p] else { continue }
            out[g] = (use, p)
        }
        return out
    }

    /// Where a flat held use stands in the world at `t`: at its part's joint, moved by its own `at` written in the
    /// part's space as flat art in it is, x right and y down; and the part's x axis there. Nil while the holder is not
    /// in the frame.
    func heldFlatJoint(_ a: Actor, _ h: (use: Int, part: Int), _ t: Double) -> (at: Point3, axis: Direction3, scale: Double)? {
        guard let (l, _) = pose(a, t), let up = skeleton(of: h.use, at: t), let part = up.world(ofGroup: h.part) else { return nil }
        return (part.moved(Point3(l.x, -l.y, 0)), part.applied(to: Direction3.right), Scene.drawnScale(up.root))
    }

    /// A flat held use's pose in the frame at `t`, as the flat lens sees it: at its part's joint moved by its `at`, at
    /// its own scale times the holder's drawn scale, and tilted by its own tilt and the part's x axis as the frame
    /// shows it. Under a camera its standing (`World.swift`) sets it down where the camera sees that joint.
    func heldFlatPose(_ a: Actor, _ h: (use: Int, part: Int), _ t: Double) -> (Pose, Double?)? {
        guard let (l, since) = pose(a, t), let (g, groupSince) = groupPose(h.part, t),
              let (q, axis, s) = heldFlatJoint(a, h, t) else { return nil }
        var p = l
        p.matrix = nil
        p.x = q.x
        p.y = env.height - q.y
        p.w = l.w * s
        p.h = l.h * s
        p.px = l.px * s
        p.py = l.py * s
        p.tilt = l.tilt + atan2(-axis.y, axis.x) * 180 / .pi
        p.alpha = l.alpha * g.alpha
        return (p, groupSince == nil ? nil : since)
    }

    /// A flat held use's standing under `camera` at `t`: its flat place, `c`, carried to its joint in the world, `q`,
    /// square to the camera at the scale a thing on the picture plane is seen at from there, and turned in the
    /// picture by how far the camera's view of the part's x axis is from the flat lens's. With no camera it is moved
    /// to its joint's depth alone.
    func heldFlatWorld(_ a: Actor, _ h: (use: Int, part: Int), at t: Double, camera: Camera?) -> Transform3? {
        guard let (p, _) = framePose(a, t), let (q, axis, _) = heldFlatJoint(a, h, t) else { return nil }
        let c = Point3(p.x, env.height - p.y, 0)
        let toQ = Transform3.move(q - .origin), fromC = Transform3.move(.origin - c)
        guard let camera else { return toQ * fromC }
        let (r, u, f) = camera.axes
        let k: Double
        switch camera.lens {
        case .perspective(let field): k = (q - camera.eye).dot(f) * tan(field / 2) * 2 / env.height
        case .orthographic(let tall): k = tall / env.height
        }
        // The part's x axis on the picture, y down, against the flat lens's.
        let picture = Scene.picture(camera, width: env.width, height: env.height)
        let h0 = picture.homogeneous(q), h1 = picture.homogeneous(q + axis)
        var turn = 0.0
        if h0.w > 0, h1.w > 0 {
            let dx = h1.x / h1.w - h0.x / h0.w, dy = h1.y / h1.w - h0.y / h0.w
            if dx * dx + dy * dy > 1e-18 { turn = atan2(dy, dx) - atan2(-axis.y, axis.x) }
        }
        let square = Transform3(simd_double4x4(columns: (
            SIMD4(r.vector * k, 0),
            SIMD4(u.vector * k, 0),
            SIMD4(-f.vector * k, 0),
            SIMD4(0, 0, 0, 1)
        )))
        // A turn by `turn` on the picture, y down, is one by `-turn` in the frame laid y up.
        return toQ * square * .turn(.z(-turn)) * fromC
    }

    /// Every joint of the use in depth whose group is `use`, in the world at `t`: its root, then each part in parent
    /// order with its own turn, its `tilt` read as a turn about z after it. Nil for a group that is no use in depth,
    /// and while the use or a part of it is not in the frame. Kept in the pass's `PoseMemo`.
    func skeleton(of use: Int, at t: Double) -> SkeletonPose? {
        guard let rig = useRigs[use] else { return nil }
        let key = PoseMemo.FrameKey(scene: ObjectIdentifier(self), thing: .group(use), t: t.bitPattern)
        if let memo = PoseMemo.current, let known = memo.skeletons[key] { return known }
        let worked = try? workedSkeleton(rig, at: t, strict: false)
        PoseMemo.current?.skeletons[key] = .some(worked)
        return worked
    }

    /// The skeleton of the use `use` at `t` worked out strictly, as the load's sweep works it: a reach's or a look's
    /// formula that fails then, or gives the wrong kind, is thrown, where a frame being drawn leaves that reach or look
    /// out. Kept in the pass's `PoseMemo` as `skeleton(of:at:)` keeps it.
    func checkedSkeleton(of use: Int, at t: Double) throws {
        guard let rig = useRigs[use] else { return }
        let worked = try workedSkeleton(rig, at: t, strict: true)
        let key = PoseMemo.FrameKey(scene: ObjectIdentifier(self), thing: .group(use), t: t.bitPattern)
        PoseMemo.current?.skeletons[key] = .some(worked)
    }

    /// The uses in depth the load's sweep works out strictly: those whose reaches or looks hold a formula, in order,
    /// each with the quiet spans of what its skeleton is worked out from, so a frame in which none of that stirs since
    /// the frame before is passed over: it would give what that frame gave.
    func sweptSkeletons() -> (uses: [Int], quiet: [ChangeSpans]) {
        let uses = useRigs.keys.sorted().filter { !useRigs[$0]!.formulas.isEmpty }
        let quiet: [ChangeSpans] = uses.map { u in
            var all: [ClosedRange<Double>] = []
            for g in formGroups(ofUse: u) {
                guard let s = stirs(of: groups[g]) else { return .unknown }
                all += s
            }
            return ChangeSpans(stirs: all, whole: false)
        }
        return (uses, quiet)
    }

    /// The skeletons of `uses` worked out strictly at frame `k`, in the pass that is under way, a failure named with
    /// its moment as a `frame` formula's is.
    func checkSkeletons(_ uses: [Int], atFrame k: Int) throws {
        let at = Double(k) / env.fps
        for u in uses {
            do {
                try checkedSkeleton(of: u, at: at)
            } catch let e as LivenError {
                throw LivenError("\(e.description) at t = \(String(format: "%.2f", at)) s (frame \(k))")
            }
        }
    }

    /// In a movie with no `frame` formula of its own to sweep, each use in depth whose reaches or looks hold a formula
    /// has its skeleton worked out strictly at every frame from the last one checked through `count`, each frame a
    /// pass of its own, so a formula that fails at some moment is refused when the movie is read, with that moment
    /// named. Where the movie has `frame` formulas, their sweep works the skeletons out in its own passes.
    func sweepSkeletons(to count: Int) throws {
        guard count > rigSwept else { return }
        defer { rigSwept = count }
        let (uses, quiet) = sweptSkeletons()
        guard !uses.isEmpty else { return }
        let fps = env.fps, first = rigSwept, keeps = keepsFrames
        try MomentMemo.during(hasMoments) {
            for k in first..<count {
                let (was, at) = (Double(k - 1) / fps, Double(k) / fps)
                let due = uses.indices.filter { i -> Bool in
                    guard k > first else { return true }
                    if let s = quiet[i].span(at: was), s == quiet[i].span(at: at) { return false }
                    return true
                }.map { uses[$0] }
                guard !due.isEmpty else { continue }
                try PoseMemo.fresh { try FrameLetMemo.during(keeps) { try checkSkeletons(due, atFrame: k) } }
            }
        }
    }

    private func workedSkeleton(_ rig: UseRig, at t: Double, strict: Bool) throws -> SkeletonPose? {
        guard let (own, _) = pose(groupAt(rig.use), t) else { return nil }
        let root: Transform3
        if let holder = rig.holder {
            // Held in a part of a use in depth: at that part's joint moved by its own `at`, written in the part's
            // space as flat art in it is, x right and y down, then at its own scale and turned by its own turn.
            guard let up = skeleton(of: holder.use, at: t), let part = up.world(ofGroup: holder.part) else { return nil }
            root = part * .move(Direction3(Double(own.x), -Double(own.y), 0)) * .scale(own.w, own.h, own.w) * .turn(own.turn)
        } else if let ride = groupAt(rig.use).pointee.route {
            // On a route: at its point at the use's travel, headed along it, at the scale it is drawn at.
            guard let (frame, _) = groupPose(rig.use, t) else { return nil }
            let m = frame.frameMatrix(group: true)
            let k = abs(Double(m.a * m.d - m.b * m.c)).squareRoot()
            root = Scene.rideRoot(ride, travel: own.travel, scale: k, turn: own.turn)
        } else {
            // Its flat place in the frame, its own `at`, `scale` and `tilt` and every group's above it, laid in the
            // world on its plane: the member's y up turned into the frame's y down and back, then its own turn.
            // The flat affine leaves z alone, so depth is scaled by the affine's own scale. A use that stands as a
            // card, and everything above it, is laid with no camera in hand: only a billboard or a held thing
            // turns with the camera, so only it asks for one.
            guard let (frame, _) = groupPose(rig.use, t) else { return nil }
            let m = frame.frameMatrix(group: true)
            let deep = abs(Double(m.a * m.d - m.b * m.c)).squareRoot()
            let place = facesCamera(.group(rig.use)) ? toWorld(.group(rig.use), at: t) : restingWorld(.group(rig.use), at: t)
            root = place * Transform3(m) * .scale(1, -1, deep) * .turn(own.turn)
        }
        var turns: [Turn3] = []
        turns.reserveCapacity(rig.parts.count)
        for g in rig.parts {
            guard let (p, _) = pose(groups[g], t) else { return nil }
            turns.append(p.turn)
        }
        var worlds = rig.skeleton.worlds(root: root, turns: turns)
        guard !rig.reaches.isEmpty || !rig.looks.isEmpty else {
            return SkeletonPose(worlds: worlds, parts: rig.parts, root: root)
        }
        let joints = rig.skeleton.joints
        // Each reach in name order, then each look, each from the turns before it and re-working what hangs below.
        for r in rig.reaches {
            guard let target = try aim(r.target, world: r.world, root: root, rig, at: t, strict: strict),
                  let amount = try amount(r.amount, rig, at: t, strict: strict), amount > 0 else { continue }
            let base = rig.skeleton.base(of: r.upper, root: root, worlds: worlds)
            let solved = Reach.solve(base: base, upperTurn: turns[r.upper], lowerTurn: turns[r.lower],
                                     lowerOffset: joints[r.lower].offset, endOffset: joints[r.end].offset, target: target, bend: r.bend)
            turns[r.upper] = amount >= 1 ? solved.upper : turns[r.upper].mixed(with: solved.upper, by: amount)
            turns[r.lower] = amount >= 1 ? solved.lower : turns[r.lower].mixed(with: solved.lower, by: amount)
            worlds = rig.skeleton.worlds(root: root, turns: turns)
        }
        for l in rig.looks {
            guard let toward = try aim(l.toward, world: l.world, root: root, rig, at: t, strict: strict),
                  let amount = try amount(l.amount, rig, at: t, strict: strict), amount > 0 else { continue }
            let base = rig.skeleton.base(of: l.part, root: root, worlds: worlds)
            let looked = Look.turn(base: base, own: turns[l.part], forward: l.forward, up: l.up, toward: toward, limit: l.limit)
            turns[l.part] = amount >= 1 ? looked : turns[l.part].mixed(with: looked, by: amount)
            worlds = rig.skeleton.worlds(root: root, turns: turns)
        }
        return SkeletonPose(worlds: worlds, parts: rig.parts, root: root)
    }

    /// A reach's target or a look's toward in the world at `t`: as written, or its formula's; one in the member's
    /// space carried by the root. Nil where a formula fails or gives no point in depth, which the load, working it
    /// out with `strict`, refuses.
    private func aim(_ aim: CastMembers.UseSkeleton.Aim, world: Bool, root: Transform3, _ rig: UseRig, at t: Double, strict: Bool) throws -> Point3? {
        let p: Point3
        switch aim {
        case .fixed(let q): p = q
        case .formula(let kept):
            let v = strict ? try rigValue(kept, rig, at: t, strict: true) : try? rigValue(kept, rig, at: t, strict: false)
            guard case .point3(let x, let y, let z)? = v else {
                if strict, let v { throw Scene.rigKind(kept, point: true, v) }
                return nil
            }
            p = Point3(x, y, z)
        }
        return world ? p : root.moved(p)
    }

    /// A reach's or a look's amount at `t`, held to 0 through 1.
    private func amount(_ amount: CastMembers.UseSkeleton.Amount, _ rig: UseRig, at t: Double, strict: Bool) throws -> Double? {
        switch amount {
        case .fixed(let a): return a
        case .formula(let kept):
            let v = strict ? try rigValue(kept, rig, at: t, strict: true) : try? rigValue(kept, rig, at: t, strict: false)
            guard case .number(let a)? = v else {
                if strict, let v { throw Scene.rigKind(kept, point: false, v) }
                return nil
            }
            return min(max(a, 0), 1)
        }
    }

    /// The refusal of a reach's or a look's formula that gives the wrong kind: a target or a toward is a point in
    /// depth, an amount a number.
    static func rigKind(_ kept: Bingo.Kept, point: Bool, _ v: Bingo.Value) -> LivenError {
        LivenError("`\(kept.path)` is `\(kept.text)`: \(point ? "a point in depth, `[x, y, z]`," : "a number from 0 to 1") for it, not \(v.kind) (\(v))")
    }

    /// A formula of a use's reach or look worked out at `t`, in the use's own time, its readers reading as the use
    /// does and a param the use moves given its value now. `travel`, `route_at` and `route_heading` read the use's own
    /// route, since a reach or a look is the use's, as a part's formula reads the route of the use it is in.
    func rigValue(_ kept: Bingo.Kept, _ rig: UseRig, at t: Double, strict: Bool) throws -> Bingo.Value {
        let own = ownTime(groupAt(rig.use), t)
        let param: ((Bingo.Symbol) throws -> Bingo.Value)? = kept.params.isEmpty || paramTracks[rig.use] == nil ? nil : { symbol in
            try self.paramValue(use: rig.use, symbol: symbol, at: t, strict: strict)
        }
        // Worked out flat where its routine can, its reads read before the run as `rigRead` reads them, and on the tree
        // where it yields or a read refuses.
        if let flat = kept.flat {
            let travel: Bingo.Value? = kept.readsTravel ? try? readRoute(Bingo.Read(what: "travel", name: "", copy: nil, offset: 0), parent: rig.use, at: t) : nil
            let numbers = flat.compiled.readsOwn ? ownNumbers(.group(rig.use)) : nil
            if let v = flat.run(kept, t: own, pose: .number(0), place: nil, strict: strict, use: param == nil ? -1 : rig.use, param: param,
                                travel: travel, own: numbers, fill: { r in try rigRead(r, kept, rig, at: t, moment: false) },
                                route: { r in try resolvedRoute(r, parent: rig.use) }) {
                return v
            }
        }
        do {
            return try kept.evaluate(t: own, pose: nil, read: { try self.rigRead($0, kept, rig, at: t, moment: false) }, strict: strict,
                                     param: param, use: param == nil ? -1 : rig.use, moment: { u in
                (pose: nil, read: { try self.rigRead($0, kept, rig, at: u, moment: true) }, names: [:], place: nil)
            })
        } catch let failure as Bingo.Failure {
            throw LivenError("`\(kept.path)` is `\(kept.text)`: \(failure)")
        }
    }

    /// What a reader in a use's reach or look formula gives at `t`: a route reader the use's own route's, and every
    /// other as the use's own formula would read it.
    private func rigRead(_ r: Bingo.Read, _ kept: Bingo.Kept, _ rig: UseRig, at t: Double, moment: Bool) throws -> Bingo.Value {
        if r.second == nil, r.what == "travel" || Bingo.routeReaders.contains(r.what) { return try readRoute(r, parent: rig.use, at: t) }
        // A reach's or a look's formula is its use's own, so `material('key')` reads the use.
        if Scene.isFixed(r.what) { return try readFixed(r, for: kept, own: .group(rig.use)) }
        return try read(r, for: kept, parent: groupAt(rig.use).pointee.parent, at: t, moment: moment)
    }

    /// Refuses, when the movie is read, a reach's or a look's formula that gives the wrong kind at the movie's start
    /// (a target or a toward a point in depth, an amount a number), and one that reads a part its own reach or look
    /// moves: where it lands would hang on itself.
    func checkRigFormulas() throws {
        for u in useRigs.keys.sorted() {
            let rig = useRigs[u]!
            func check(_ kept: Bingo.Kept, point: Bool, moves top: [Int], owner: String) throws {
                let moved = Set(top.flatMap { rig.moved(from: $0) }.map { rig.parts[$0] })
                for r in kept.reads() {
                    for y in try reached(r, for: kept) {
                        if case .group(let g) = y, moved.contains(g) {
                            throw LivenError("`\(kept.path)` reads `\(r.name)`, which \(owner) moves: where it aims cannot hang on where it lands")
                        }
                    }
                }
                let v = try rigValue(kept, rig, at: 0, strict: true)
                switch (point, v) {
                case (true, .point3), (false, .number): break
                default: throw Scene.rigKind(kept, point: point, v)
                }
            }
            for r in rig.reaches {
                let owner = "the reach `\(r.name)`"
                if case .formula(let k) = r.target { try check(k, point: true, moves: [r.upper], owner: owner) }
                if case .formula(let k) = r.amount { try check(k, point: false, moves: [r.upper], owner: owner) }
            }
            for l in rig.looks {
                let owner = "the look `\(l.name)`"
                if case .formula(let k) = l.toward { try check(k, point: true, moves: [l.part], owner: owner) }
                if case .formula(let k) = l.amount { try check(k, point: false, moves: [l.part], owner: owner) }
            }
        }
    }

    /// The things the formulas of each use's reaches and looks read, beside the use's group, for what stirs it: its
    /// own use and parts left out, whose poses its skeleton reads already.
    func rigReadEdges() throws -> [Target: [Target]] {
        var out: [Target: [Target]] = [:]
        for (u, rig) in useRigs {
            let own = Set([u] + rig.parts)
            for (_, kept) in rig.formulas {
                for r in kept.reads() where r.what != "land" && r.what != "leave" {
                    for y in try reached(r, for: kept) {
                        if case .group(let g) = y, own.contains(g) { continue }
                        out[.group(u), default: []].append(y)
                    }
                }
            }
        }
        return out
    }
}

extension Scene {
    /// The use in depth the group `g` is a part of, and its place among the use's parts; the place -1 for the use
    /// itself, whose joint is its root. Nil for a group of no use in depth.
    func jointOf(_ g: Int) -> (use: Int, index: Int)? {
        if useRigs[g] != nil { return (g, -1) }
        for (u, rig) in useRigs { if let i = rig.parts.firstIndex(of: g) { return (u, i) } }
        return nil
    }

    /// Every group a read of a joint of `x` is worked out from: the whole skeleton of its use, every part and the use,
    /// since a skeleton is worked out whole. Nil for a thing that is no part of a use in depth.
    func jointReach(_ x: Target) -> [Target]? {
        guard case .group(let g) = x, let (u, _) = jointOf(g), let rig = useRigs[u] else { return nil }
        return [.group(u)] + rig.parts.map(Target.group)
    }

    /// Where `x`, no part of a use in depth, stands in the world at `t`, `[x, y, z]` with y up: its `at` in the frame
    /// laid on z = 0 for a thing on the picture plane or at a moment no camera sees, and else where its standing puts
    /// its `at`. A card's turn and a billboard's or a held thing's turn to the camera are each about that point, so no
    /// camera moves it; only a thing inside a billboard or a held thing is carried by the camera's turn of what holds it.
    func worldPlace(_ r: Bingo.Read, _ x: Target, at t: Double) throws -> Bingo.Value {
        let a = actor(x)
        guard let (p, _) = framePose(a, t) else {
            throw Bingo.Failure(offset: r.offset, expected: "`world('\(r.name)')`: it is not in the frame at \(CastMembers.written(t)) s")
        }
        var place = Transform3.frame(height: env.height)
        if plane(of: x) != Scene.picturePlane, seenByCamera(at: t) {
            let turned = a.parent.map { facesCamera(.group($0)) } ?? false
            if let s = placing(of: x, at: t, camera: turned ? camera(at: t) : nil) { place = s * place }
        }
        let q = place.moved(Point3(Double(p.x), Double(p.y), 0))
        return .point3(q.x, q.y, q.z)
    }

    /// The refusal of a joint read of a thing that is no part of a use in depth.
    static func noJoint(_ what: String, _ name: String) -> String {
        "`\(what)('\(name)')`: `\(name)` is no part of a use of a member in depth: a joint is read off a part, `<use>/<part>` in a movie and the part's own name in its member"
    }

    /// The turn of a transform in depth, its scale taken out: its three axes made unit and read as one turn.
    static func turn(of m: Transform3) -> Turn3 {
        let c = m.matrix.columns
        func unit(_ v: SIMD4<Double>) -> SIMD3<Double> { let a = SIMD3(v.x, v.y, v.z); let l = simd_length(a); return l > 0 ? a / l : a }
        return Turn3(simd_quatd(simd_double3x3(unit(c.0), unit(c.1), unit(c.2))))
    }

    /// What a joint reader gives at `t` of the part (or the use) `x`: its place in the world, where the camera
    /// draws it or a point of its space, in the space of the group `parent`, its turn in the world or its transform.
    func jointValue(_ r: Bingo.Read, _ x: Target, parent: Int?, at t: Double) throws -> Bingo.Value {
        if r.what == "world" {
            if let refusal = inDepthRefusal(r.what, r.name, x) { throw Bingo.Failure(offset: r.offset, expected: refusal) }
            var joint = false
            if case .group(let g) = x, jointOf(g) != nil { joint = true }
            if !joint { return try worldPlace(r, x, at: t) }
        }
        guard case .group(let g) = x, let (u, i) = jointOf(g) else {
            throw Bingo.Failure(offset: r.offset, expected: Scene.noJoint(r.what, r.name))
        }
        guard let pose = skeleton(of: u, at: t) else {
            throw Bingo.Failure(offset: r.offset, expected: "`\(r.what)('\(r.name)')`: its use is not in the frame at \(CastMembers.written(t)) s")
        }
        let world = i < 0 ? pose.root : pose.worlds[i]
        switch r.what {
        case "joint", "world":
            let p = world.moved(.origin)
            return .point3(p.x, p.y, p.z)
        case "joint_turn":
            return .turn(Scene.turn(of: world))
        case "joint_frame":
            return .transform(world)
        default:
            let local = r.local.map { Point3($0[0], $0[1], $0[2]) } ?? .origin
            guard let seen = formLens(at: t).seen(world.moved(local)) else {
                throw Bingo.Failure(offset: r.offset, expected: "`joint_seen('\(r.name)')`: it stands at or behind the camera's eye at \(CastMembers.written(t)) s")
            }
            let q = intoSpace(ofParent: parent, x: Double(seen.point.x), y: Double(seen.point.y), tilt: 0, w: 0, h: 0, at: t)
            return .point(q.x, q.y)
        }
    }
}
