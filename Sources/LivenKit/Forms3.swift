import Foundation
import CoreGraphics
import LivenEngine

/// A form: a shape `in` a part of a member in depth, written in measures of the member and drawn by the outline the
/// camera sees of it. Each frame the scene works its outline out on the picture, the frame's x right and y down, from
/// its use's skeleton (`Scene.skeleton(of:at:)`) through the camera of the moment, or the flat camera where the movie
/// states none (`Scene.formDrawn`). Three kinds: a `limb` between two joints, a `ball` and a `block`; and a `mesh`
/// (`Meshes.swift`), drawn by its surface at its true place rather than by an outline.
protocol Form: Shape {
    /// Its paint, as a `path`'s.
    var paint: Paint { get }
}

extension Form {
    /// A form is drawn by the scene, which hands its kind the outline on the picture; asked alone it draws nothing.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] { [] }
    var standsInDepth: Bool { true }
}

/// A place a form names: a part's joint by the part's name, or three numbers in its own part's space, y up.
enum FormPoint: Equatable {
    case joint(String)
    case at(Point3)

    /// The value `key` of `t` read as a form's place: a part's name, or `[x, y, z]`.
    static func read(_ t: Table, _ key: String) throws -> FormPoint? {
        guard let v = t.values[key] else { return nil }
        if let name = v as? String { return .joint(name) }
        guard let d = try? t.numbers(key, count: [3]), d.allSatisfy(\.isFinite) else {
            throw LivenError("\(t.here(key)) is a part's name, its joint, or three numbers `[x, y, z]` in the part's own space")
        }
        return .at(Point3(d[0], d[1], d[2]))
    }

    /// Whether `value` is written as a form writes a place: a name, or three numbers.
    static func isForm(_ value: Any?) -> Bool {
        if value is String { return true }
        if let a = value as? [Any] { return a.count == 3 }
        return false
    }
}

/// A limb in a part of a member in depth: today's `limb` between two places in depth, each a part's joint or three
/// numbers in its part's space, its widths and swell in member px.
struct LimbForm: Form {
    let from: FormPoint
    let to: FormPoint
    /// The limb as today's kind reads it, its ends set aside: widths, swell, belly, flat ends, lit, shade and paint.
    let limb: LimbShape
    /// How far behind its use's root joint, member px, it stands before it takes its far tone, and the limb in it.
    let far: Double?
    let farLimb: LimbShape?
    var paint: Paint { limb.paint }

    /// Whether a `limb` table writes a limb in depth: either end a part's name or three numbers.
    static func isForm(_ t: Table) -> Bool { FormPoint.isForm(t.values["from"]) || FormPoint.isForm(t.values["to"]) }

    init(_ t: Table, _ env: Env) throws {
        guard let from = try FormPoint.read(t, "from"), let to = try FormPoint.read(t, "to") else {
            throw LivenError("`\(t.path)`: a limb in depth runs between `from` and `to`, each a part's name or three numbers")
        }
        if from == to { throw LivenError("\(t.here("to")) is where `from` is: a limb runs between two places") }
        self.from = from
        self.to = to
        // Today's limb reads everything else; its ends are put by the scene in each frame.
        var values = t.values
        values["from"] = [0.0, 0.0]
        values["to"] = [1.0, 0.0]
        values["far"] = nil
        limb = try LimbShape(Table(values, path: t.path, written: t.written), env)
        if let deeper = try FormTones.deeper(t, env) {
            far = deeper.far
            var farValues = deeper.values
            farValues["from"] = [0.0, 0.0]
            farValues["to"] = [1.0, 0.0]
            farLimb = try LimbShape(Table(farValues, path: t.path, written: t.written), env)
        } else {
            far = nil
            farLimb = nil
        }
    }
}

/// A ball's or a block's tones: `lit`, which turns its two tones on (a ball's the share of its width the light falls
/// on; a block's faces are lit or not by the way they turn), `shade`, the paint of what the light does not fall on,
/// and `far`, member px behind its use's root joint past which its color and shade are each taken one step deeper.
struct FormTones {
    let lit: Double?
    let shade: Fill?
    let far: Double?
    let farPaint: Paint?
    let farShade: Fill?

    init(_ t: Table, _ env: Env, paint: Paint, kind: String) throws {
        lit = try t.number("lit")
        if let lit {
            guard (0...1).contains(lit) else {
                throw LivenError("\(t.here("lit")) is the share of the \(kind)'s width the light falls on, from 0 to 1")
            }
            if case .gradient? = paint.fill {
                throw LivenError("\(t.here("lit")): a \(kind) lit in two tones takes a color, not a gradient, as its `color`")
            }
            guard paint.fill != nil else { throw LivenError("\(t.here("lit")): a \(kind) with `fill = false` has no body for the light to fall on") }
            guard let s = try Fill.read(t, "shade", env.style) else {
                throw LivenError("\(t.here("shade")) is missing: a lit \(kind)'s shade side is painted in it")
            }
            if case .gradient = s { throw LivenError("\(t.here("shade")) is a color, a role or hex, not a gradient") }
            shade = s
        } else {
            if t.has("shade") { throw LivenError("\(t.here("shade")) paints the side away from the light, so it goes with `lit`") }
            shade = nil
        }
        if let deeper = try FormTones.deeper(t, env) {
            far = deeper.far
            let table = Table(deeper.values, path: t.path, written: t.written)
            farPaint = try Paint(table, env, color: "blue")
            farShade = try Fill.read(table, "shade", env.style)
        } else {
            far = nil; farPaint = nil; farShade = nil
        }
    }

    /// The depth `far` takes a form's color and shade to: one step deeper, as the mannequin's `shade(c, 1.25)`.
    static let farDepth = 1.25

    /// A form's `far` and its table with its color and shade each taken `farDepth` deeper; nil where it writes none.
    static func deeper(_ t: Table, _ env: Env) throws -> (far: Double, values: [String: Any])? {
        guard let far = try t.number("far") else { return nil }
        guard far >= 0, far.isFinite else { throw LivenError("\(t.here("far")) is how far, px, behind its use's root joint the form takes its far tone, 0 or more") }
        guard t.values["fill"] as? Bool != false, let color = t.values["color"] == nil ? "blue" : t.values["color"] as? String, env.style.gradients[color] == nil else {
            throw LivenError("\(t.here("far")): a form's far tone is its flat `color` a step deeper, and this one is painted " + (t.values["fill"] as? Bool == false ? "with no fill" : "in a gradient"))
        }
        var values = t.values
        values["far"] = nil
        values["color"] = try Shade.of(color, depth: farDepth, style: env.style)
        if let shade = t.values["shade"] as? String, env.style.gradients[shade] == nil {
            values["shade"] = try Shade.of(shade, depth: farDepth, style: env.style)
        }
        return (far, values)
    }
}

/// A ball: a sphere about `at` of `radius`, its outline a circle on the picture.
struct BallShape: Form {
    let at: FormPoint
    var radius: Double
    let paint: Paint
    let tones: FormTones

    init(_ t: Table, _ env: Env) throws {
        at = try FormPoint.read(t, "at") ?? .at(.origin)
        radius = try t.require("radius", try t.number("radius"))
        guard radius > 0, radius.isFinite else { throw LivenError("\(t.here("radius")) is the ball's radius in px, above 0") }
        paint = try Paint(t, env, color: "blue")
        tones = try FormTones(t, env, paint: paint, kind: "ball")
    }
}

/// A block: a box about `at`, `size = [w, h, d]` along its part's x, y and z, its outline the hull of its eight
/// corners on the picture with each corner rounded by `radius`.
struct BlockShape: Form {
    let at: FormPoint
    let size: [Double]
    var radius: Double
    let paint: Paint
    let tones: FormTones

    init(_ t: Table, _ env: Env) throws {
        at = try FormPoint.read(t, "at") ?? .at(.origin)
        guard let s = try? t.numbers("size", count: [3]) else {
            throw LivenError(t.has("size") ? "\(t.here("size")) is three numbers `[w, h, d]`, along the part's x, y and z" : "`\(t.path)` needs `size`, three numbers `[w, h, d]`")
        }
        guard s.allSatisfy({ $0 > 0 && $0.isFinite }) else { throw LivenError("\(t.here("size")) is three lengths, each above 0") }
        size = s
        radius = try Corners.radius(t)
        paint = try Paint(t, env, color: "blue")
        tones = try FormTones(t, env, paint: paint, kind: "block")
    }
}

/// How the picture sees a place in the world: through a camera, or through the flat camera that lays the frame on
/// z = 0 with y turned over; or, as a shadow lens, how a light lays it on a floor: slid along the light onto the
/// floor's plane and taken into the floor's own frame coordinates.
struct FormLens {
    let camera: Camera?
    let width: Double, height: Double
    private let clip: Transform3?
    /// A shadow lens's light, toward it and of length 1, the floor's plane with its normal on the light's side, the
    /// transform from the world into the floor's frame coordinates, and that transform's scale across the plane.
    let onto: (light: Direction3, plane: Plane, back: Transform3, k: Double)?

    init(camera: Camera?, width: Double, height: Double) {
        self.camera = camera
        self.width = width
        self.height = height
        clip = camera?.clip(aspect: width / height)
        onto = nil
    }

    /// The shadow lens of a light `light` (toward it, of length 1) onto `plane`, whose normal stands on the light's
    /// side, `back` taking the world into the floor's frame coordinates at `k` of them a unit of the world.
    init(onto plane: Plane, light: Direction3, back: Transform3, k: Double, width: Double, height: Double) {
        camera = nil
        self.width = width
        self.height = height
        clip = nil
        onto = (light, plane, back, k)
    }

    /// A place of the world on the picture: where it falls, the projection's scale across the line of sight there
    /// (picture px a unit of the world), and its distance along the line of sight. Nil at or behind the eye. Under
    /// the flat camera the scale is 1 and the distance is `-z`, so a nearer place is the one further toward the viewer.
    func seen(_ p: Point3) -> (point: CGPoint, k: Double, w: Double)? {
        if let onto {
            // Slid along the light until it meets the floor and read there; its distance is how far it slid.
            let lean = onto.light.dot(onto.plane.normal), slid = onto.plane.distance(to: p) / max(lean, 1e-9)
            guard lean > 1e-9, let q = onto.back.applied(to: p - onto.light * slid) else { return nil }
            return (CGPoint(x: q.x, y: q.y), onto.k, slid)
        }
        guard let camera, let clip else { return (CGPoint(x: p.x, y: height - p.y), 1, -p.z) }
        let w = (p - camera.eye).dot(camera.axes.forward)
        guard w > 1e-9 else { return nil }
        let h = clip.homogeneous(p)
        guard h.w != 0 else { return nil }
        let point = CGPoint(x: (h.x / h.w + 1) / 2 * width, y: (1 - h.y / h.w) / 2 * height)
        let k: Double
        switch camera.lens {
        case .perspective(let field): k = height / (2 * w * tan(field / 2))
        case .orthographic(let tall): k = height / tall
        }
        return (point, k, w)
    }

    /// The way from `p` toward the eye: straight out of the frame under the flat camera.
    func toward(_ p: Point3) -> Direction3 {
        guard let camera else { return .near }
        switch camera.lens {
        case .perspective: return (camera.eye - p).unit ?? camera.axes.forward * -1
        case .orthographic: return camera.axes.forward * -1
        }
    }

    /// The way away from the light `from` (unit, toward the light) at `p`, as the picture shows it, of length 1: the
    /// projection of a short step from `p` along `-from`. Nil where the light falls straight along the line of sight.
    func away(at p: Point3, from l: Direction3) -> CGVector? {
        guard let sp = seen(p), let sq = seen(p - l * max(1 / max(sp.k, 1e-9), 1e-6)) else { return nil }
        let vx = sq.point.x - sp.point.x, vy = sq.point.y - sp.point.y, len = hypot(vx, vy)
        guard len > 1e-12 else { return nil }
        return CGVector(dx: vx / len, dy: vy / len)
    }
}

extension Scene {
    /// Where a form or a mark stands in its use: the use's rig and the part it is in, by place among the rig's parts;
    /// and for a mark, the form it lies on, by shape index, and the side it faces in its part's space (nil for the
    /// front, shown from both sides).
    struct FormPlace {
        var use: Int
        var part: Int
        var over: Int? = nil
        /// For a lock, the mesh of its part it grows from, kept apart from `over` so it is drawn as a mesh and holds marks.
        var root: Int? = nil
        var side: Direction3? = nil
        /// For a mark over a mesh, the address on the mesh its art is laid about.
        var address: SurfaceAddress? = nil
        /// For a mark over a mesh, whether its art is painted in its mesh's tones.
        var toned = false
        /// For a mark on a slab, the face it lies on: 1 the front, -1 the back.
        var face: Double? = nil
        /// For a mark over a cage, the place on the cage's chart its art is laid about.
        var chart: ChartAddress? = nil

        /// Whether this is a mark laid as art over a mesh, about an address on a loft or on a slab's face: art is
        /// clipped and combined in its flat plane and lifted onto its surface.
        var isArt: Bool { over != nil && (address != nil || face != nil || chart != nil) }
    }

    /// One form or mark as it is drawn at a moment: its kind with its widths and radii on the picture, its box, the
    /// affine from its own space into the frame's, an outline on the picture where the kind is drawn from one, and its
    /// nearness; and for an outline, its paint and, where it is lit in two tones, its shade and the part of the
    /// picture its color falls on.
    struct FormDrawn {
        var shape: Shape
        var w: Double, h: Double
        var transform: CGAffineTransform
        var path: CGPath?
        /// The least distance along the line of sight of any of its points (Spec: a limb's ends less their radii, a
        /// ball's center less its radius, a block's nearest corner); a mark's, its form's less 1e-6.
        var near: Double
        /// Under a camera, the distance its sheet is set down at: a form's own nearness, and a mark's its form's, so a
        /// mark lies on its form's very sheet and the depth buffer never sets the form in front of it.
        var sheet: Double
        /// For a lit limb, the way away from the light in its own space.
        var away: CGVector?
        /// The paint of the outline `path`: the form's own, or its far tone's.
        var paint: Paint? = nil
        /// The paint of what the light does not fall on, and where its color falls: a ball's lit side, past the line
        /// square to the light's way; a block's faces turned to the light. Nil draws it in its color alone.
        var shade: Fill? = nil
        /// A mesh's tones past its shade and its shine's color, which a `frame.color` replaces as it does the shade.
        var deeper: [Fill] = []
        var shineFill: Fill? = nil
        var lit: Lit? = nil
        /// For a mesh: the transform from its own space into the world, which places its item, and its surface.
        var solid: Transform3? = nil
        var surface: Surface? = nil

        enum Lit {
            /// A region the color is filled into: the outline cut to it is filled in color.
            case side(CGPath)
            /// Faces filled in color, within the outline.
            case faces(CGPath)
        }

        /// A mesh's surface as it is drawn: its triangles, the facing past which it is in color, its place in the
        /// world for its normals, the way toward the light, and the band it settles its depth in under the flat camera.
        struct Surface {
            var mesh: SurfaceMesh
            var threshold: Double
            var toWorld: Transform3
            var light: Direction3
            var band: Int
            /// Flat art laid on a mesh: in its color alone, over its mesh.
            var art = false
            /// Art laid `toned`: in its color and its mesh's shade, stepped as its mesh is.
            var toned = false
            /// Whether `mesh` is art's fill; art with no fill has its stroke there.
            var filled = true
            /// Art's stroke beside its fill, cut flat and lifted as the fill is.
            var stroke: SurfaceMesh? = nil
            /// Its tones blended rather than stepped, its cap of shine's width, 0 for none, and its pattern.
            var smooth = false
            var shine = 0.0
            /// How many steps down its ramp every sample starts (`tone`); toned art takes its mesh's.
            var toneStart = 0
            /// How many steps deeper it is painted where another surface shades it from the light (`shaded`); toned art
            /// takes its mesh's.
            var shaded = 0
            var pattern: SurfacePaint.Pattern? = nil
            /// For a mesh bent through parts, the bones it bends by now.
            var bones: SurfaceBones? = nil
            /// How it is pressed on its use's floor now; nil for one that is not.
            var press: SurfacePress? = nil
            /// The color its back faces are painted, seen through a hole in it; nil for its front's.
            var inside: CGColor? = nil
            /// The line the painter draws where it ends in front of another surface or crosses one, as its mesh
            /// writes it (`edge_line`); nil for none, and for art, which is its host's.
            var edgeLine: MeshShape.EdgeLineKeys? = nil
            /// For a mesh that tones its hollows, how many tones the light steps it through: the tones it holds past
            /// them are its hollows'. Nil for one that tones none.
            var hollow: Int? = nil
            /// The step of the size it is drawn at (`Scene.drawnStep`), which everything cut for it is cut by.
            var step = 1
            /// For art, the surfaces it lies on, as they are painted in this frame (`SurfacePaint.host`); for a shell,
            /// its host's, which art over the shell lies on too. Empty for any other surface.
            var host: [SurfaceMesh] = []
            /// For art over a cage blended between its baked shapes, those shapes and each one's amount now, by which
            /// the cage is marked where it is painted (`SurfacePaint.hostMorph`); nil for any other.
            var hostMorph: SurfaceMorph? = nil
            var hostAmounts: [Float] = []
            /// Its lit finish, painted smooth in linear light; nil for its stepped tones.
            var lit: SurfacePaint.Lit? = nil
            /// For a cage blended between its baked shapes, the shapes, whose `base` is `mesh`, and each one's amount
            /// now (`Scene.cageMorphDrawn`); nil for a surface painted as its mesh stands.
            var morph: SurfaceMorph? = nil
            var amounts: [Float] = []
        }
    }

    /// The keys a form does not take, each needing a meaning in depth of its own.
    static let formRefused = ["wobble", "edge", "core", "clip", "trace", "op", "echo", "physics", "cast", "floor", "glow",
                              "corner", "tilt", "skew", "pivot", "on", "fly", "move", "tuck", "stand", "plane", "depth", "toned"]
    /// The keys a mark does not take: it is flat art laid on its form, placed in its plane by `at`, `size` and `tilt`.
    /// A `clip` and an `op` are taken only by art over a mesh, among art at its own address (`markCombined`).
    static let markRefused = ["wobble", "edge", "core", "trace", "echo", "physics", "cast", "floor", "glow",
                              "on", "fly", "tuck", "stand", "plane", "depth"]
    /// The keys a mark takes only over a mesh: art there is clipped and combined in its flat plane before it is lifted.
    static let markCombined = ["clip", "op"]
    /// The ways a mark's `side` names, in its part's space.
    static let markSides: [String: Direction3] = ["front": .near, "back": Direction3(0, 0, -1), "left": Direction3(-1, 0, 0),
                                                  "right": .right, "top": .up, "bottom": Direction3(0, -1, 0)]
    /// The `frame` keys a form takes: those that paint it, its order and its own measures.
    static let formFrameKeys = ["color", "stroke", "stroke_width", "opacity", "z", "draw", "radius", "width", "swell"]

    /// Refuses, when the shape is read, what a form does not take.
    static func checkForm(_ t: Table, kind: String) throws {
        for key in formRefused where t.has(key) {
            throw LivenError("\(t.here(key)): a `\(kind)` in depth is drawn by the outline the camera sees of it, and takes no `\(key)`")
        }
        if let frame = t.values["frame"] as? [String: Any] {
            for key in frame.keys.sorted() where !formFrameKeys.contains(key) {
                throw LivenError("`\(t.path).frame.\(key)`: a `\(kind)` in depth stands where its joints put it, so its `frame` takes \(formFrameKeys.joined(separator: ", "))")
            }
        }
    }

    /// Each form's and mark's place in its use, by shape index, from the uses in depth: a form stands in a part of one,
    /// and every other shape there is a mark, which names the form of its part it lies on by `over` and may say its
    /// `side`; `over` and `side` are refused anywhere else.
    static func formPlaces(actors: [Actor], groups: [Actor], useRigs: [Int: UseRig], table: (Int) -> Table, here: (Int) -> String) throws -> [Int: FormPlace] {
        var parts: [Int: (use: Int, part: Int)] = [:]
        for (u, rig) in useRigs { for (i, g) in rig.parts.enumerated() { parts[g] = (u, i) } }
        let partOf = parts
        /// Shape `n`'s place and whether it is a mark, nil for a flat shape outside any use in depth; read through
        /// the index so no actor is copied whole.
        func formPlace(_ n: Int) throws -> (FormPlace, Bool)? {
            guard let shape = actors[n].shape else { return nil }
            let inDepth = actors[n].parent.flatMap { partOf[$0] }
            if shape.standsInDepth {
                guard let p = inDepth else {
                    throw LivenError("\(here(n)): a `\(actors[n].kind)` in depth stands in a part of a cast member whose joints give three numbers")
                }
                return (FormPlace(use: p.use, part: p.part), false)
            }
            let t = table(n)
            guard let p = inDepth else {
                for key in ["over", "side", "address", "toned"] where t.has(key) {
                    throw LivenError("\(t.here(key)): a mark lies on a form, in a part of a member whose joints give three numbers")
                }
                if t.has("far"), shape is LimbShape {
                    throw LivenError("\(t.here("far")): a limb takes its far tone by how far it stands behind its use's root joint, so only in a part of a member in depth")
                }
                return nil
            }
            guard t.has("over") else {
                if shape is LimbShape {
                    throw LivenError("\(here(n)): a limb in a part of a member in depth runs between two joints: its `from` and `to` are parts' names or three numbers")
                }
                throw LivenError("\(here(n)): a `\(actors[n].kind)` in a part of a member in depth is a mark, flat art laid on a form: name the form it lies on with `over`")
            }
            guard shape is Outlined else {
                throw LivenError("\(t.here("over")): a mark is laid on its form by its outline, and a `\(actors[n].kind)` has none (`liven shapes`)")
            }
            for key in markRefused where t.has(key) {
                throw LivenError("\(t.here(key)): a mark lies on its form as the camera sees it, and takes no `\(key)`")
            }
            var side: Direction3?
            if let v = t.values["side"] {
                if let word = v as? String {
                    guard let way = markSides[word] else {
                        throw LivenError("\(t.here("side")) is front, back, left, right, top or bottom, or three numbers, not `\(word)`")
                    }
                    side = way
                } else {
                    guard let d = try? t.numbers("side", count: [3]), let way = Direction3(d[0], d[1], d[2]).unit else {
                        throw LivenError("\(t.here("side")) is front, back, left, right, top or bottom, or three numbers `[x, y, z]` not all 0, in its part's space")
                    }
                    side = way
                }
            }
            return (FormPlace(use: p.use, part: p.part, over: -1, side: side), true)
        }
        var out: [Int: FormPlace] = [:]
        var marks: [Int] = []
        // Each shape's place, or its refusal, is its own: worked across the cores above the build's floor, each range
        // stopping at its first refusal, and the ranges taken in order, so the refusal thrown is the first in the file.
        let split = Cores.workers > 1 && (actors.count >= Scene.buildFloor || Cores.ignoresFloors) ? Cores.workers : 1
        let ranges = Cores.chunks(actors.count, workers: split) { range -> (placed: [(Int, FormPlace, Bool)], refused: Error?) in
            var placed: [(Int, FormPlace, Bool)] = []
            for n in range {
                do {
                    if let (place, mark) = try formPlace(n) { placed.append((n, place, mark)) }
                } catch {
                    return (placed, error)
                }
            }
            return (placed, nil)
        }
        for range in ranges {
            for (n, place, mark) in range.placed {
                out[n] = place
                if mark { marks.append(n) }
            }
            if let refused = range.refused { throw refused }
        }
        // Each mark's form: the form of its own part whose `id` it names.
        for n in marks {
            let t = table(n)
            guard let name = try t.string("over") else { throw LivenError("\(t.here("over")) is the `id` of the form the mark lies on") }
            let form = out.keys.sorted().first { m in
                guard out[m]?.over == nil, actors[m].parent == actors[n].parent, let id = table(m).values["id"] as? String else { return false }
                return id == name || id.hasSuffix("/" + name)
            }
            guard let form else {
                throw LivenError("\(t.here("over")) names `\(name)`, which is no form's `id` in the mark's own part: a mark lies on a limb, a ball, a block or a mesh of its part")
            }
            out[n]?.over = form
            if actors[form].shape is ReliefShape {
                throw LivenError("\(t.here("over")) names `\(name)`, a relief, which is part of the surface of the mesh it shapes: lay the mark over that mesh, and it follows the relief")
            }
            if actors[form].shape is RegionShape {
                throw LivenError("\(t.here("over")) names `\(name)`, a region, which is part of the surface of the mesh it lies on: lay the mark over that mesh, and it follows the region")
            }
            // Over a mesh, a mark is flat art laid about an address on its surface or on a slab's face; over another
            // form, on a side.
            if let mesh = actors[form].shape as? MeshShape {
                if let caged = mesh.cage, !caged.charted {
                    throw LivenError("\(t.here("over")) names `\(name)`, a cage with no chart: art lies on a cage by its chart, so give its `cage` the `seams` it is cut along (`seams = []` for one that lies flat uncut)")
                }
                if mesh.thick == nil, t.has("side") {
                    throw LivenError("\(t.here("side")): a mark over a mesh is flat art laid on its surface at its `address`, and takes no `side`")
                }
                if t.has("stroke"), t.has("draw") {
                    throw LivenError("\(t.here("draw")): a stroke over a mesh is lifted onto it whole, and takes no `draw`")
                }
                if case .gradient? = (actors[n].shape as? Outlined)?.paint.fill {
                    throw LivenError("\(t.here("color")): a mark over a mesh is flat art in one color, and takes no gradient")
                }
                if case .gradient? = (actors[n].shape as? Outlined)?.paint.stroke {
                    throw LivenError("\(t.here("stroke")): a mark over a mesh is flat art in one color, and takes no gradient")
                }
                if let v = t.values["toned"] {
                    guard let toned = v as? Bool else { throw LivenError("\(t.here("toned")) is true or false: whether the art is painted in its mesh's tones") }
                    out[n]?.toned = toned
                }
                if let caged = mesh.cage {
                    out[n]?.chart = try Scene.chartAddress(t, caged)
                    continue
                }
                if mesh.thick != nil {
                    // A slab's mark lies flat on its front or its back face, written as the slab's path is.
                    if t.has("address") {
                        throw LivenError("\(t.here("address")): a mark on a mesh extruded from `d` lies on its front or back face, which its `side` names; it takes no `address`")
                    }
                    let word = (t.values["side"] as? String) ?? (t.has("side") ? "" : "front")
                    guard word == "front" || word == "back" else {
                        throw LivenError("\(t.here("side")) is `front` or `back`, the face of the slab the mark lies on: a mark on its wall is not offered")
                    }
                    out[n]?.side = nil
                    out[n]?.face = word == "front" ? 1 : -1
                    continue
                }
                guard let a = try? t.numbers("address", count: [2]), a.allSatisfy(\.isFinite), (0...1).contains(a[0]) else {
                    throw LivenError(t.has("address") ? "\(t.here("address")) is `[along, around]`: the share of the mesh's axis from 0 to 1, and degrees from its front"
                                                      : "`\(t.path)` lies on a mesh: give it `address = [along, around]`, the share of the mesh's axis from 0 to 1 and degrees from its front")
                }
                let turned = a[1].truncatingRemainder(dividingBy: 360)
                out[n]?.address = SurfaceAddress(a[0], turned < 0 ? turned + 360 : turned)
            } else if t.has("address") {
                throw LivenError("\(t.here("address")): a mark lies on a \(actors[form].kind) by its `side`; an `address` places art on a mesh")
            } else if t.has("toned") {
                throw LivenError("\(t.here("toned")): a mark lies on a \(actors[form].kind) in its own color; `toned` paints art over a mesh in the mesh's tones")
            } else {
                for key in markCombined where t.has(key) {
                    throw LivenError("\(t.here(key)): a mark lies on its form as the camera sees it, and takes no `\(key)`; art over a mesh takes one")
                }
            }
        }
        // Art over a mesh is clipped and combined in its flat plane about its address, so what it names is art over
        // the same mesh at the same address.
        for n in marks where out[n]?.isArt == true {
            let t = table(n)
            func shares(_ m: Int) -> Bool {
                out[m]?.over == out[n]?.over && out[m]?.address == out[n]?.address && out[m]?.face == out[n]?.face && out[m]?.chart == out[n]?.chart
            }
            if let c = actors[n].clip, !shares(c) {
                throw LivenError("\(t.here("clip")) names `\(try t.string("clip") ?? "")`, which is not art over the same mesh at the same `address`: art over a mesh is clipped only by art laid at its own address")
            }
            let of = (t.values["of"] as? [Any])?.compactMap { $0 as? String } ?? (t.values["of"] as? String).map { [$0] } ?? []
            for (i, m) in actors[n].operands.enumerated() where !shares(m) {
                throw LivenError("`\(t.path).of[\(i)]` names `\(i < of.count ? of[i] : "")`, which is not art over the same mesh at the same `address`: art over a mesh is combined only with art laid at its own address")
            }
        }
        try meshRoots(actors: actors, places: &out, table: table)
        return out
    }

    /// The plane form or mark `n`'s item lies on: its form's, and a lock's its first host's, so a mesh, the locks that
    /// grow from it and the marks over any of them are one group under a camera.
    func formPlane(_ n: Int) -> Int {
        var m = formPlaces[n]?.over ?? n, steps = 0
        while let h = formPlaces[m]?.root, steps <= Scene.rootChain { m = h; steps += 1 }
        return m
    }

    /// The use's scale on the world, member px to world units: the mean length of its root's three axes.
    static func drawnScale(_ root: Transform3) -> Double {
        let x = root.applied(to: Direction3.right).length, y = root.applied(to: Direction3.up).length, z = root.applied(to: Direction3.near).length
        return (x + y + z) / 3
    }

    /// The step a mesh drawn at `scale` times its written size is cut for: 1 at or under its written size, and above
    /// it the power of two at or over the scale, held to 256, so uses near in size share a cut. A scale a rounding
    /// above a power of two stays on it.
    static func drawnStep(scale: Double) -> Int {
        guard scale > 1 else { return 1 }
        return Int(min(256, pow(2, (log2(scale) - 1e-6).rounded(.up))))
    }

    /// The step the mesh `n`, or the mesh the art `n` lies over, is drawn at in `pose` through `lens`: its use's scale
    /// times the lens's own where the mesh's part stands. 1 for anything else.
    func drawnStep(of n: Int, pose: SkeletonPose, lens: FormLens) -> Int {
        guard let own = formPlaces[n] else { return 1 }
        let m = own.over ?? n
        guard actors[m].shape is MeshShape, let place = formPlaces[m], place.part < pose.worlds.count else { return 1 }
        return Scene.drawnStep(scale: Scene.drawnScale(pose.root) * (lens.seen(pose.worlds[place.part].moved(.origin))?.k ?? 1))
    }

    /// The same at `t`, its use's skeleton worked out as it stands then.
    func drawnStep(of n: Int, at t: Double, lens: FormLens) -> Int {
        guard let place = formPlaces[n], let pose = skeleton(of: place.use, at: t) else { return 1 }
        return drawnStep(of: n, pose: pose, lens: lens)
    }

    /// The camera a form is seen by at `t`: the movie's, or none, which sees the frame flat.
    func formLens(at t: Double) -> FormLens { formLens(camera(at: t)) }

    /// The lens a form is seen through by `camera`, none the flat one.
    func formLens(_ camera: Camera?) -> FormLens { FormLens(camera: camera, width: env.width, height: env.height) }

    /// Form `n` as it is drawn at `t` in the pose `p`, seen through `lens`: nil while its use is not in the frame, and
    /// in a frame where any of its points is at or behind the eye.
    func formDrawn(_ n: Int, _ p: Pose, at t: Double, lens: FormLens) -> FormDrawn? {
        guard let place = formPlaces[n], let rig = useRigs[place.use], let pose = skeleton(of: place.use, at: t) else { return nil }
        if let over = place.over { return markDrawn(n, over: over, side: place.side, address: place.address, at: t, lens: lens) }
        let part = pose.worlds[place.part]
        let s = Scene.drawnScale(pose.root)
        let world = { (q: FormPoint) in Scene.formWorld(q, rig: rig, pose: pose, part: part) }
        // The light's way, toward it, and how far behind its use's root joint the form must stand to take its far tone.
        let light = Direction3((actors[n].light ?? SceneLight.panel(style: env.style)).from).unit
        let rootJoint = rig.skeleton.joints.firstIndex { $0.parent == nil } ?? 0
        let rootW = lens.seen(pose.worlds[rootJoint].moved(.origin))?.w
        func isFar(_ far: Double?, near: Double) -> Bool {
            guard let far, let rootW else { return false }
            return near - rootW > far * s
        }
        switch actors[n].shape {
        case let form as LimbForm:
            guard let a = world(form.from), let b = world(form.to), let sa = lens.seen(a), let sb = lens.seen(b) else { return nil }
            let near = min(sa.w - form.limb.width[0] / 2 * s, sb.w - form.limb.width[1] / 2 * s)
            var limb = isFar(form.far, near: near) ? form.farLimb ?? form.limb : form.limb
            if let framed = Scene.framedLimb(limb, p.framed) { limb = framed }
            let mk = (sa.k + sb.k) / 2
            limb.width = [limb.width[0] * sa.k * s, limb.width[1] * sb.k * s]
            limb.swell = limb.swell.map { $0 * mk * s }
            let dx = sb.point.x - sa.point.x, dy = sb.point.y - sa.point.y
            let length = hypot(dx, dy), angle = atan2(dy, dx)
            let middle = CGPoint(x: (sa.point.x + sb.point.x) / 2, y: (sa.point.y + sb.point.y) / 2)
            var away: CGVector?
            // The light's way on the picture at the limb's middle, turned into the limb's own space.
            if limb.lit != nil, let light, let v = lens.away(at: a.mixed(with: b, by: 0.5), from: light) {
                let c = cos(-angle), sn = sin(-angle)
                away = CGVector(dx: v.dx * c - v.dy * sn, dy: v.dx * sn + v.dy * c)
            }
            return FormDrawn(shape: limb, w: length, h: limb.thickness,
                             transform: CGAffineTransform(translationX: middle.x, y: middle.y).rotated(by: angle), path: nil, near: near, sheet: near, away: away)
        case let ball as BallShape:
            guard let c = world(ball.at), let sc = lens.seen(c) else { return nil }
            let r = (p.radius ?? ball.radius) * sc.k * s
            let path = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r), transform: nil)
            let near = sc.w - ball.radius * s
            let far = isFar(ball.tones.far, near: near)
            var drawn = FormDrawn(shape: ball, w: 2 * r, h: 2 * r, transform: CGAffineTransform(translationX: sc.point.x, y: sc.point.y),
                                  path: path, near: near, sheet: near, away: nil, paint: far ? ball.tones.farPaint : ball.paint)
            if let lit = ball.tones.lit {
                drawn.shade = far ? ball.tones.farShade : ball.tones.shade
                // Its color falls short of the line square to the light's way, `(lit − 0.5)` of its diameter from its
                // center away from the light: all of it at 1, none at 0.
                if let light, let v = lens.away(at: c, from: light) {
                    let d = (lit - 0.5) * 2 * r, reach = 4 * r + 1
                    let base = CGPoint(x: v.dx * d, y: v.dy * d), across = CGVector(dx: -v.dy * reach, dy: v.dx * reach)
                    let back = CGVector(dx: -v.dx * reach * 2, dy: -v.dy * reach * 2)
                    let side = CGMutablePath()
                    side.addLines(between: [CGPoint(x: base.x + across.dx, y: base.y + across.dy), CGPoint(x: base.x - across.dx, y: base.y - across.dy),
                                            CGPoint(x: base.x - across.dx + back.dx, y: base.y - across.dy + back.dy), CGPoint(x: base.x + across.dx + back.dx, y: base.y + across.dy + back.dy)])
                    side.closeSubpath()
                    drawn.lit = .side(side)
                }
            }
            return drawn
        case let block as BlockShape:
            guard let c = world(block.at) else { return nil }
            let hx = part.applied(to: Direction3(block.size[0] / 2, 0, 0))
            let hy = part.applied(to: Direction3(0, block.size[1] / 2, 0))
            let hz = part.applied(to: Direction3(0, 0, block.size[2] / 2))
            var seen: [(point: CGPoint, k: Double, w: Double)] = []
            for i in 0..<8 {
                let corner = c + hx * (i & 1 == 0 ? -1 : 1) + hy * (i & 2 == 0 ? -1 : 1) + hz * (i & 4 == 0 ? -1 : 1)
                guard let sc = lens.seen(corner) else { return nil }
                seen.append(sc)
            }
            let hull = Scene.hull(seen.map(\.point))
            guard hull.count >= 3 else { return nil }
            let box = CGRect(x: hull.map(\.x).min()!, y: hull.map(\.y).min()!, width: 0, height: 0)
            let right = hull.map(\.x).max()!, bottom = hull.map(\.y).max()!
            let center = CGPoint(x: (box.minX + right) / 2, y: (box.minY + bottom) / 2)
            let outline = CGMutablePath()
            outline.addLines(between: hull.map { CGPoint(x: $0.x - center.x, y: $0.y - center.y) })
            outline.closeSubpath()
            let k = seen.map(\.k).reduce(0, +) / Double(seen.count)
            let path = Corners.rounded(outline, radius: (p.radius ?? block.radius) * k * s)
            let near = seen.map(\.w).min()!
            let far = isFar(block.tones.far, near: near)
            var drawn = FormDrawn(shape: block, w: right - box.minX, h: bottom - box.minY, transform: CGAffineTransform(translationX: center.x, y: center.y),
                                  path: path, near: near, sheet: near, away: nil, paint: far ? block.tones.farPaint : block.paint)
            if block.tones.lit != nil {
                drawn.shade = far ? block.tones.farShade : block.tones.shade
                // Each face the camera sees and the light falls on, in color: a face's corners are those whose bit for
                // its axis is its sign, taken round in order.
                let faces = CGMutablePath()
                let halves = [hx, hy, hz]
                for axis in 0..<3 {
                    for sign in [-1.0, 1.0] {
                        guard let normal = (halves[axis] * sign).unit, let light else { continue }
                        let middle = c + halves[axis] * sign
                        guard normal.dot(lens.toward(middle)) > 0, normal.dot(light) > 0 else { continue }
                        let others = [0, 1, 2].filter { $0 != axis }
                        let bit = sign > 0 ? 1 << axis : 0
                        let round = [(0, 0), (1, 0), (1, 1), (0, 1)].map { (u, v) in bit | (u << others[0]) | (v << others[1]) }
                        faces.addLines(between: round.map { CGPoint(x: seen[$0].point.x - center.x, y: seen[$0].point.y - center.y) })
                        faces.closeSubpath()
                    }
                }
                drawn.lit = .faces(faces)
            }
            return drawn
        case let mesh as MeshShape:
            if mesh.shell != nil {
                guard let host = place.root else { return nil }
                return shellDrawn(n, mesh: mesh, host: host, pose: pose, at: t, lens: lens, isFar: isFar)
            }
            let step = drawnStep(of: n, pose: pose, lens: lens)
            var rooted = risenSized(n, step: step, at: t)
            // A cage whose `frame.points` moves its points by its params as a straight blend of them is painted from
            // its shapes baked once, by their amounts now; any other is smoothed again from its points, by the map
            // its level keeps.
            var morphed: (morph: SurfaceMorph, amounts: [Float])?
            if let cage = rooted?.cage {
                if let found = cageMorphDrawn(n, made: cage, step: step, at: t) {
                    morphed = found
                    rooted?.mesh = found.morph.base
                } else if let points = framedCagePoints(n, p) {
                    // The open shares cast at rest at this step ride each vertex where its points move it.
                    let moved = cage.mesh(step: step, points: points)
                    if let share = rooted?.mesh.openShare, share.count == moved.positions.count {
                        rooted?.mesh = moved.opened(share)
                    } else {
                        rooted?.mesh = moved
                    }
                }
            }
            return meshDrawn(mesh, rooted: rooted, use: place.use, part: part, ride: meshRide(n, pose: pose, at: t), pose: pose, light: light, lens: lens,
                             step: step, finish: litFinish(n, mesh, loft: rooted?.loft), slab: openedSlab(n, mesh, step: step), morph: morphed, isFar: isFar) {
                meshPress(n, p, mesh: $0, bones: $1, solid: $2, at: t, lens: lens, morph: morphed)
            }
        default:
            return nil
        }
    }

    /// A form's place `q` in the world, in the use's skeleton `pose`, `part` the world of the part the form is in.
    static func formWorld(_ q: FormPoint, rig: UseRig, pose: SkeletonPose, part: Transform3) -> Point3? {
        switch q {
        case .at(let local): return part.moved(local)
        case .joint(let name):
            guard let j = rig.names.firstIndex(of: name) else { return nil }
            return pose.worlds[j].moved(.origin)
        }
    }

    /// Mark `n` laid on form `over` facing `side` as it is drawn at `t`: its outline in its own px, as its pose in its
    /// part places it, flattened and carried onto the plane through the form's center facing `side`, set out to the
    /// form's surface, and through the camera onto the picture. Nil while its side faces away from the eye.
    func markDrawn(_ n: Int, over: Int, side: Direction3?, address: SurfaceAddress? = nil, at t: Double, lens: FormLens) -> FormDrawn? {
        guard let place = formPlaces[over], let rig = useRigs[place.use], let pose = skeleton(of: place.use, at: t),
              let (formPose, _) = framePose(actors[over], t), let form = formDrawn(over, formPose, at: t, lens: lens) else { return nil }
        if let mesh = actors[over].shape as? MeshShape {
            if let face = formPlaces[n]?.face { return slabArtDrawn(n, mesh: mesh, form: form, face: face, at: t, lens: lens) }
            if formPlaces[n]?.chart != nil { return cageArtDrawn(n, over: over, mesh: mesh, form: form, at: t, lens: lens) }
            guard let address else { return nil }
            return meshArtDrawn(n, over: over, mesh: mesh, form: form, address: address, at: t, lens: lens)
        }
        let part = pose.worlds[place.part]
        let world = { (q: FormPoint) in Scene.formWorld(q, rig: rig, pose: pose, part: part) }
        let normal = side ?? .near
        // The form's center and how far its surface stands from it along the side, in member px.
        let center: Point3, surface: Double
        switch actors[over].shape {
        case let limb as LimbForm:
            guard let a = world(limb.from), let b = world(limb.to) else { return nil }
            center = a.mixed(with: b, by: 0.5)
            surface = (limb.limb.width[0] + limb.limb.width[1]) / 4
        case let ball as BallShape:
            guard let c = world(ball.at) else { return nil }
            center = c
            surface = formPose.radius ?? ball.radius
        case let block as BlockShape:
            guard let c = world(block.at) else { return nil }
            center = c
            surface = (abs(normal.x) * block.size[0] + abs(normal.y) * block.size[1] + abs(normal.z) * block.size[2]) / 2
        default:
            return nil
        }
        // The plane's axes in the part: its x and its y down, turned with the normal by the shortest turn from +z.
        let turn = Turn3(from: .near, to: normal)
        let ax = part.applied(to: turn.turned(Direction3.right)), ay = part.applied(to: turn.turned(Direction3(0, -1, 0)))
        let out = part.applied(to: normal)
        let origin = center + out * surface
        if side != nil, out.dot(lens.toward(origin)) <= 0 { return nil }
        guard let (own, _) = self.pose(actors[n], t), let outlined = framedShape(actors[n], own) as? Outlined,
              let flat = Scene.placed(outlined.outline(w: own.w, h: own.h), by: own) else { return nil }
        var lines: [[CGPoint]] = []
        for run in Tessellator.flatten(flat, tolerance: 0.25) {
            var line: [CGPoint] = []
            for q in run {
                guard let seen = lens.seen(origin + ax * q.x + ay * q.y) else { return nil }
                line.append(seen.point)
            }
            if line.count > 1 { lines.append(line) }
        }
        let points = lines.flatMap { $0 }
        guard let x0 = points.map(\.x).min(), let x1 = points.map(\.x).max(), let y0 = points.map(\.y).min(), let y1 = points.map(\.y).max() else { return nil }
        let mid = CGPoint(x: (x0 + x1) / 2, y: (y0 + y1) / 2)
        let path = CGMutablePath()
        let closes = outlined.paint.fill != nil
        for line in lines {
            path.addLines(between: line.map { CGPoint(x: $0.x - mid.x, y: $0.y - mid.y) })
            if closes { path.closeSubpath() }
        }
        return FormDrawn(shape: actors[n].shape!, w: x1 - x0, h: y1 - y0, transform: CGAffineTransform(translationX: mid.x, y: mid.y),
                         path: path, near: form.near - 1e-6, sheet: form.sheet, away: nil, paint: outlined.paint)
    }

    /// A drawn form's or mark's marks in the frame `f`: an outline in its paint, or where it is lit in two tones,
    /// filled in its shade and then in its color where the light falls; a limb draws itself.
    static func formOps(_ drawn: FormDrawn, _ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        if let surface = drawn.surface { return try meshOps(surface, drawn, f) }
        guard let path = drawn.path, let own = drawn.paint else { return try drawn.shape.ops(f, env) }
        let paint = own.at(f)
        guard let shade = f.tint?.dark.map({ Fill.color($0) }) ?? drawn.shade else { return paint.ops(path, f) }
        let box = CGSize(width: f.w, height: f.h)
        let body: [PaintOp]
        switch drawn.lit {
        // Each lit region is the outline cut to it, a second fill and no clip, so a resting form is kept.
        case .side(let side)?: body = paint.fillOps(path.intersection(side, using: .winding), w: f.w, h: f.h)
        case .faces(let faces)?: body = paint.fillOps(faces.intersection(path, using: .winding), w: f.w, h: f.h)
        case nil: body = []
        }
        return [.fill(path, rule: .winding, ink: shade, box: box)] + body + paint.strokeOps(path, w: f.w, h: f.h, drawn: f.drawn)
    }

    /// The convex hull of `points`, anticlockwise on a y-up page (clockwise as the picture shows it), no point in line.
    static func hull(_ points: [CGPoint]) -> [CGPoint] {
        let sorted = points.sorted { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }
        guard sorted.count > 2 else { return sorted }
        func cross(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> Double { (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x) }
        var lower: [CGPoint] = [], upper: [CGPoint] = []
        for q in sorted {
            while lower.count >= 2, cross(lower[lower.count - 2], lower[lower.count - 1], q) <= 1e-9 { lower.removeLast() }
            lower.append(q)
        }
        for q in sorted.reversed() {
            while upper.count >= 2, cross(upper[upper.count - 2], upper[upper.count - 1], q) <= 1e-9 { upper.removeLast() }
            upper.append(q)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }

    /// How near form `n` stands at `t`, for its place in the frame's draw order (nearer in front); nil while it is
    /// not drawn.
    func formNear(_ n: Int, at t: Double) -> Double? {
        guard let (p, _) = framePose(actors[n], t) else { return nil }
        return formDrawn(n, p, at: t, lens: formLens(at: t))?.near
    }

    /// The groups whose poses a form of the use `u` reads: the use's own, each of its parts', and for a use held in a
    /// part of a use in depth, the holder's too.
    func formGroups(ofUse u: Int) -> [Int] {
        guard let rig = useRigs[u] else { return [] }
        var out = [u] + rig.parts
        var holder = rig.holder, steps = 0
        while let h = holder, let up = useRigs[h.use], steps <= useRigs.count {
            out += [h.use] + up.parts
            holder = up.holder
            steps += 1
        }
        return out
    }
}
