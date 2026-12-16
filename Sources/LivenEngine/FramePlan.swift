import CoreGraphics
import Foundation
import simd

/// One picture as a list of things to paint, in painter's order: what a frame draws and in what order, said as
/// data, which the painter paints. It holds no Metal.
package struct FramePlan {
    /// The frame's space.
    package var width: Double, height: Double
    /// The picture's pixels, before any supersampling.
    package var pixels: (width: Int, height: Int)
    /// The frame's space to the picture's pixels, top left origin: what `makeCanvas` scales a picture by.
    package var toPixels: CGAffineTransform = .identity
    /// Painter's order: each over everything before it.
    package var items: [Item] = []

    /// The camera the picture is seen by; nil for a flat picture, whose items are set down in the frame's
    /// space as they always were.
    package var camera: Camera?
    /// Where the plan's items stand in the world, under a camera; nil for the frame, laid on z = 0 with y up.
    package var space: Transform3?
    /// The camera's focus, under a camera with an aperture; nil, everything sharp and the depth thrown away.
    package var focus: Focus?

    /// What stands sharp and how much the rest blurs: what stands `distance` from the camera along its line of
    /// sight is sharp, and a thing at the distance `s` is blurred by `aperture · |s − distance| / s` px at 1080,
    /// `aperture` for what stands far behind, more for what stands near, never more than `most`.
    package struct Focus: Equatable {
        package var distance: Double
        package var aperture: Double
        package init(distance: Double, aperture: Double) {
            self.distance = distance
            self.aperture = aperture
        }

        /// The most a pixel is blurred, in px at 1080.
        package static let most = 24.0
        /// The picture's shorter side its blurs are said at.
        package static let side = 1080.0

        /// The blur in px of a picture `w` by `h` of a thing `s` from the camera.
        package func blur(at s: Double, width w: Int, height h: Int) -> Double {
            let k = Double(min(w, h)) / Self.side
            guard s > 0 else { return Self.most * k }
            return min(Self.most, aperture * abs(s - distance) / s) * k
        }
    }

    package init(width: Double, height: Double, pixels: (width: Int, height: Int), toPixels: CGAffineTransform = .identity, items: [Item] = [], view: PaintStore.View? = nil,
                 camera: Camera? = nil, space: Transform3? = nil) {
        self.width = width
        self.height = height
        self.pixels = pixels
        self.toPixels = toPixels
        self.items = items
        self.view = view
        self.camera = camera
        self.space = space
    }

    /// Whether the picture is seen through a camera.
    package var deep: Bool { camera != nil }

    /// The plan's space to the picture's pixels, in homogeneous form. Under a camera: the plan's space laid in
    /// the world (`space`, or the frame on z = 0 with y up), seen by the camera, and its clip coordinates laid on
    /// the picture with y down, keeping w and turning z over, so the painter's depth runs from 1 at the camera's
    /// near plane to 0 at its far one: reversed z, which spends a float's precision where depth needs it. The
    /// camera's own clip coordinates are Metal's and are not turned; only the painter's use of its buffer is.
    /// Flat: `toPixels`, with z set to half of w.
    package var world: Transform3 {
        guard let camera else {
            let m = toPixels
            return Transform3(simd_double4x4(columns: (
                SIMD4(Double(m.a), Double(m.b), 0, 0),
                SIMD4(Double(m.c), Double(m.d), 0, 0),
                SIMD4(0, 0, 0, 0),
                SIMD4(Double(m.tx), Double(m.ty), 0.5, 1)
            )))
        }
        let w = Double(pixels.width), h = Double(pixels.height)
        let viewport = Transform3(simd_double4x4(rows: [
            SIMD4(w / 2, 0, 0, w / 2),
            SIMD4(0, -h / 2, 0, h / 2),
            SIMD4(0, 0, -1, 1),
            SIMD4(0, 0, 0, 1),
        ]))
        return viewport * camera.clip(aspect: w / h) * (space ?? .frame(height: height))
    }

    /// Pixels a unit of the plan's space spans at w = 1, which a line widened on screen is scaled by: the lens's
    /// pixels per unit of the camera's space times the most the plan's space is stretched in the world. 1 flat.
    package var focal: Double {
        guard let camera else { return 1 }
        let h = Double(pixels.height)
        let lens: Double
        switch camera.lens {
        case .perspective(let fieldOfView): lens = (h / 2) / tan(fieldOfView / 2)
        case .orthographic(let height): lens = h / height
        }
        return lens * (space ?? .frame(height: height)).planeStretch
    }

    /// The box in the picture's pixels of `rect`, in a shape's space, through `m`, the shape's space to the
    /// pixels: its four corners divided by w, or the whole picture where any corner stands at or behind the eye.
    /// A flat plan's is the rect through the flat affine.
    package func pixelBox(_ rect: CGRect, through m: Transform3) -> CGRect {
        guard deep else { return rect.applying(m.flattened) }
        let whole = CGRect(x: 0, y: 0, width: pixels.width, height: pixels.height)
        var box = CGRect.null
        for corner in [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)] {
            let h = m.homogeneous(Point3(Double(corner.x), Double(corner.y), 0))
            guard h.w > 1e-6 else { return whole }
            box = box.union(CGRect(x: h.x / h.w, y: h.y / h.w, width: 0, height: 0))
        }
        return box
    }

    /// The largest stretch, in pixels per unit of a shape's space, of `m` (the shape's space to the pixels) at the
    /// corners of `rect`: what a shape seen through a camera is cut for. Each corner's is the larger singular value
    /// of the 2 by 2 derivative of its place on the picture; a corner at or behind the eye is passed over.
    package static func stretch(of rect: CGRect, through m: Transform3) -> Double {
        let c = m.matrix.columns
        let corners = rect.isNull || rect.isInfinite ? [CGPoint.zero]
            : [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)]
        var most = 0.0
        for corner in corners {
            let h = m.homogeneous(Point3(Double(corner.x), Double(corner.y), 0))
            guard h.w > 1e-6 else { continue }
            let w2 = h.w * h.w
            let dx = (SIMD2(c.0.x, c.0.y) * h.w - SIMD2(h.x, h.y) * c.0.w) / w2
            let dy = (SIMD2(c.1.x, c.1.y) * h.w - SIMD2(h.x, h.y) * c.1.w) / w2
            most = max(most, Tessellator.stretch(CGAffineTransform(a: dx.x, b: dx.y, c: dy.x, d: dy.y, tx: 0, ty: 0)))
        }
        return most
    }

    /// Whether what the store keeps of a thing, set down by `moved`, would be cut at another scale step in this
    /// picture than it was kept at: a camera has brought it nearer or taken it farther. The plan that asks gives
    /// such a thing afresh, so the picture is the one painted from nothing. Never so in a flat plan, whose kept
    /// things are cut for the one transform they are kept under, nor for a thing kept whole, which is cut in each
    /// picture. `world` is the plan's own, worked out once by a caller that asks of many things.
    package func cutsAnew(_ kept: PaintStore.Kept, moved: Transform3?, world: Transform3) -> Bool {
        guard deep, kept.marks != nil else { return false }
        let by = Double(MetalPainter.sampleFactor(pixels.width, pixels.height))
        return !kept.cutAsKept(moved: moved, world: world) { Tessellator.tolerance(stretch: Self.stretch(of: kept.box, through: world * $0), deviceScale: by) }
    }

    /// What the operations reach in their own space: a fill's outline's box, a stroke's grown by half its width
    /// and as far as a miter or a square cap carries it past that, and a picture's rect.
    package static func reach(of ops: [PaintOp]) -> CGRect {
        var box = CGRect.null
        for op in ops {
            var reach = CGRect.null
            switch op {
            case let .fill(path, _, _, _):
                reach = path.boundingBoxOfPath
            case let .stroke(path, style, _, _, lineSpace):
                let far = style.join == .miter ? max(style.miterLimit, 1.5) : 1.5
                let grow = style.width / 2 * far * (lineSpace.map(Tessellator.stretch) ?? 1)
                reach = path.boundingBoxOfPath
                if !reach.isNull, !reach.isInfinite { reach = reach.insetBy(dx: -grow, dy: -grow) }
            case let .image(_, rect, _, _):
                reach = rect.standardized
            case let .surface(mesh, paint):
                let b = paint.drawnBounds(of: mesh)
                reach = CGRect(x: b.min.x, y: b.min.y, width: b.max.x - b.min.x, height: b.max.y - b.min.y)
            default:
                break
            }
            if reach.isNull || reach.isInfinite || reach.isEmpty && reach.width == 0 && reach.height == 0 { continue }
            box = box.union(reach)
        }
        return box
    }

    /// Whether any of the operations is a surface.
    package static func holdsSurface(_ ops: [PaintOp]) -> Bool {
        ops.contains { if case .surface = $0 { true } else { false } }
    }

    /// Where an item reaches in its own space, as points: the eight corners of the box holding its surfaces where it
    /// holds one, else the four corners of what its operations reach (`reach(of:)`), at z 0. None for an item that
    /// reaches nothing.
    package static func corners(of item: Item) -> [Point3] {
        corners(of: item.ops)
    }

    /// The same of operations.
    package static func corners(of ops: [PaintOp]) -> [Point3] {
        var points: [Point3] = []
        for op in ops { if case let .surface(mesh, paint) = op { points += paint.drawnBounds(of: mesh).corners } }
        if !points.isEmpty, let held = Box3(holding: points) { return held.corners }
        return corners(of: reach(of: ops))
    }

    /// The four corners of a box in a shape's space, at z 0; none for a null or endless one.
    package static func corners(of box: CGRect) -> [Point3] {
        guard !box.isNull, !box.isInfinite else { return [] }
        return [Point3(box.minX, box.minY, 0), Point3(box.maxX, box.minY, 0), Point3(box.minX, box.maxY, 0), Point3(box.maxX, box.maxY, 0)]
    }

    /// The items gathered into the groups they are painted in, in the order the groups are painted. The items that
    /// share a plane are one group, in their listed order, standing at the place of the first of them; any other
    /// item is a group alone. A flat plan paints its items as listed, each a group. Under a camera the groups go far
    /// to near, each at the mean depth of its items' corners through `world` (the plan's space to the pixels), so
    /// the depth buffer has only what order cannot settle left to settle (the depth reversed, far is the smaller);
    /// a group with no corner before the eye stands at the far plane, and groups at one depth keep their listed
    /// order.
    package func groups(world: Transform3) -> [[Int]] {
        groups(world: world) { ($0.place, Self.reach(of: $0.ops)) }
    }

    /// The same, with where each item stands told by `extent`: its place and the box of what it reaches in its own
    /// space, or nil for an item whose marks the plan does not hold.
    package func groups(world: Transform3, extent: (Item) -> (place: Transform3, box: CGRect)?) -> [[Int]] {
        keyedGroups(world: world, extent: extent).map(\.indices)
    }

    /// The same, each group with the depth it is ordered by: the mean of its corners', or exactly their one depth
    /// where every corner stands at it, so groups on one plane face on to the camera stand at one depth and keep
    /// their listed order. Every key is 0 flat.
    package func keyedGroups(world: Transform3, extent: (Item) -> (place: Transform3, box: CGRect)?) -> [(key: Double, indices: [Int])] {
        keyedGroups(world: world, reaching: { item in
            guard let (place, box) = extent(item), !box.isNull, !box.isInfinite else { return nil }
            return (place, Self.holdsSurface(item.ops) ? Self.corners(of: item) : Self.corners(of: box))
        })
    }

    /// The same, with where each item stands told as its place and the points it reaches in its own space.
    package func keyedGroups(world: Transform3, reaching: (Item) -> (place: Transform3, corners: [Point3])?) -> [(key: Double, indices: [Int])] {
        guard deep else { return items.indices.map { (0, [$0]) } }
        var gathered: [(indices: [Int], sum: Double, count: Int, least: Double, most: Double)] = []
        var ofPlane: [Int: Int] = [:]
        for (i, item) in items.enumerated() {
            let g: Int
            if let plane = item.plane, let found = ofPlane[plane] {
                g = found
                gathered[g].indices.append(i)
            } else {
                g = gathered.count
                gathered.append(([i], 0, 0, .infinity, -.infinity))
                if let plane = item.plane { ofPlane[plane] = g }
            }
            guard let (place, corners) = reaching(item) else { continue }
            let m = world * place
            for corner in corners {
                let h = m.homogeneous(corner)
                guard h.w > 1e-6 else { continue }
                let depth = h.z / h.w
                gathered[g].sum += depth
                gathered[g].count += 1
                gathered[g].least = min(gathered[g].least, depth)
                gathered[g].most = max(gathered[g].most, depth)
            }
        }
        let keyed = gathered.enumerated().map { g -> (at: Int, key: Double, indices: [Int]) in
            let e = g.element
            let key = e.count == 0 ? 0 : e.least == e.most ? e.least : e.sum / Double(e.count)
            return (g.offset, key, e.indices)
        }
        return keyed.sorted { $0.key != $1.key ? $0.key < $1.key : $0.at < $1.at }.map { ($0.key, $0.indices) }
    }

    /// What an item is of.
    package enum Source: Hashable {
        /// Shape `n`.
        case shape(Int)
        /// Shape `n`'s light edge.
        case edge(Int)
        /// Shape `n` as it stood `j` gaps of its echo ago.
        case echo(Int, Int)
        /// The ground, and with shots whatever stands in its place: a card, a scrim.
        case ground
        case card
        /// The light of shape `n`'s cell.
        case light(Int)
        /// Shape `n`'s glow, drawn just under it.
        case glow(Int)
        /// The `j`th contact shadow drawn before shape `n`.
        case contact(Int, Int)
        /// The `j`th step of the lamp tinting shape `n`, drawn right after it.
        case lamp(Int, Int)
        /// A pip's window.
        case window
        /// A pile's window `i`.
        case pile(Int)
        /// A pile's tray.
        case tray
    }

    /// How an item reaches the picture.
    package enum Route {
        /// Its meshes go straight into the main pass.
        case direct
        /// Its operations are flattened into a layer, which is then set down as one quad.
        case layered
        /// Its operations are flattened into a layer of which only its shadow, a glow, is set down: the blurred
        /// light of its coverage, under the item that draws the marks themselves.
        case glow
    }

    /// How an item with operations reaches the picture.
    package enum Way: Equatable {
        case direct, layered
    }

    /// The way of an item with these operations, at this alpha, under this shadow. Core Graphics flattens every
    /// shape in a transparency layer, so its marks fade as one and cast one shadow; the direct way is the cases
    /// where that layer changes nothing. One mark fades as a layer of it would, and a hard shadow of a mark in
    /// one color is the mark again, moved. Several marks at an alpha of 1 with no shadow are themselves.
    /// Everything else is flattened: several marks that fade or cast a shadow, any soft shadow, and a hard
    /// shadow of a gradient or a picture, whose alpha the shadow must follow.
    package static func way(_ ops: [PaintOp], opacity: Double, shadow: PaintShadow?) -> Way {
        // A surface fades by its own two draws and casts no shadow: it is never flattened.
        if holdsSurface(ops) { return .direct }
        let cast = shadow.flatMap { $0.color.w > 0 ? $0 : nil }
        var layers = false, pictures = false
        for op in ops {
            switch op {
            case .image: pictures = true
            case .beginLayer: layers = true
            default: break
            }
        }
        // A layer of its own inside its marks is set down among them, which a flattened item's cannot be: no
        // kind asks for both, and the painter refuses one that would.
        if layers { return opacity == 1 && cast == nil ? .direct : .layered }
        guard let cast else { return ops.count > 1 && opacity < 1 ? .layered : .direct }
        if cast.blur != 0 || ops.count > 1 || pictures { return .layered }
        if let ink = ops.first?.ink, case .gradient = ink { return .layered }
        return .direct
    }

    /// A shape whose outline an item is drawn inside, or under whose line it is, in the frame's space.
    package struct Mask: Hashable {
        package var shape: Int
        /// A traced line's width; nil for an outline's inside.
        package var width: Double?
        /// What the mask covers: where any part covers, each filled by its own rule. One part for a shape's own
        /// outline or a traced line; a union read only as a clip gives each operand as it stands
        /// so its coverage needs no boolean operation.
        package var parts: [Part]

        package struct Part: Hashable {
            package var path: CGPath
            package var rule: CGPathFillRule
            package init(path: CGPath, rule: CGPathFillRule, shape: Int) {
                self.path = path
                self.rule = rule
                self.shape = shape
            }

            /// The shape the part is the outline of: the mask's own, or an operand of a union.
            package var shape: Int
        }

        package init(shape: Int, width: Double? = nil, path: CGPath, rule: CGPathFillRule) {
            self.init(shape: shape, width: width, parts: [Part(path: path, rule: rule, shape: shape)])
        }

        package init(shape: Int, width: Double? = nil, parts: [Part]) {
            self.shape = shape
            self.width = width
            self.parts = parts
        }

        /// The box that holds every part.
        package var box: CGRect { parts.reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) } }
    }

    /// What makes an item one that may be kept and used again: the shape it is of, whether it is the shape or
    /// its light edge, and the moment its shape and every shape it is drawn inside have stopped by. At any
    /// time past `from` the item is the same marks under the same transform, at the same alpha, inside the same
    /// masks. Under a camera a kept item's place may be another picture's, which kept it first at the place its
    /// own plan gave: the painter sets the kept rows down by the difference between the two.
    package struct Keep: Hashable {
        package var shape: Int
        package var edge = false
        package var from: Double
        /// For a surface cut for the size it is drawn at, the step it was cut at: kept at one step, it is not the
        /// item a picture at another asks for.
        package var step = 1

        package init(shape: Int, edge: Bool = false, from: Double, step: Int = 1) {
            self.shape = shape
            self.edge = edge
            self.from = from
            self.step = step
        }
    }

    package struct Item {
        package var source: Source
        /// The shape's space to the plan's; the identity for operations already in the frame.
        package var place: Transform3 = .identity
        package var ops: [PaintOp] = []
        /// The item's alpha after any fade.
        package var opacity: Double = 1
        /// The style's shadow, in the picture's pixels.
        package var shadow: PaintShadow?
        /// In the order a clip narrows by them: the outlines, the item's own first and then each group's above it,
        /// then the lines in the same order.
        package var clips: [Mask] = []
        /// The moment the masks stand as, and the space they are in: a panel's transform, the identity for a
        /// whole frame. Two items whose masks are of the same shapes at one moment in one space share them.
        package var clipMoment: Double = 0
        package var clipSpace: Transform3 = .identity
        /// A split shot's half in the picture's pixels, through a panel's transform where there is one.
        package var scissor: CGRect?
        package var route: Route
        /// Nil for a transient item.
        package var keep: Keep?
        /// Whether the drawing's store already holds the item, so the plan did not pose it or ask its kind for
        /// its marks: it carries what a frame alone decides, its shadow, its scissor and its masks' moment.
        package var stored = false
        /// For a stored item under a thing the Stage is moving: the affine, in the frame's space, its marks take
        /// after their own place. An item planned afresh carries the affine in its place.
        package var moved: Transform3?
        /// Whether a mask stands otherwise than it rests, moved with a thing the Stage is moving: its coverage
        /// is this picture's own, neither read from the store nor kept in it.
        package var clipsMoved = false
        /// The plane the item is drawn on: items that share one keep their listed order among themselves, and the
        /// depth buffer settles the rest. Nil for an item that is a plane of its own.
        package var plane: Int?

        package init(source: Source, place: Transform3 = .identity, ops: [PaintOp] = [], opacity: Double = 1, shadow: PaintShadow? = nil,
                     clips: [Mask] = [], clipMoment: Double = 0, clipSpace: Transform3 = .identity, scissor: CGRect? = nil, route: Route,
                     keep: Keep? = nil, stored: Bool = false, moved: Transform3? = nil, clipsMoved: Bool = false, plane: Int? = nil) {
            self.source = source
            self.place = place
            self.ops = ops
            self.opacity = opacity
            self.shadow = shadow
            self.clips = clips
            self.clipMoment = clipMoment
            self.clipSpace = clipSpace
            self.scissor = scissor
            self.route = route
            self.keep = keep
            self.stored = stored
            self.moved = moved
            self.clipsMoved = clipsMoved
            self.plane = plane
        }
    }

    /// What the plan was told the drawing's store holds, which the painter reads the stored items from.
    package var view: PaintStore.View?

    /// Whether an item with its marks hides everything painted before it: one solid rect in one color at an
    /// alpha of 1, inside no mask and no scissor, that holds the whole picture. A page's ground is one. Under a
    /// camera nothing is said to cover, since what stands in front is settled by depth and not by order.
    package func covers(_ item: Item) -> Bool {
        guard !deep, let rect = Self.solidRect(item) else { return false }
        let m = item.place.flattened.concatenating(toPixels)
        guard m.b == 0, m.c == 0 else { return false }
        return rect.applying(m).contains(CGRect(x: 0, y: 0, width: pixels.width, height: pixels.height))
    }

    /// The rect an item paints solid, in its own space, wherever it is placed: one rect in one color at an alpha
    /// of 1, at an opacity of 1, direct, inside no mask and no scissor. Nil for anything else. A shadow it casts
    /// falls under it, so it hides nothing the rect does not.
    package static func solidRect(_ item: Item) -> CGRect? {
        guard item.opacity == 1, item.clips.isEmpty, item.scissor == nil, item.ops.count == 1, case .direct = item.route,
              case let .fill(path, _, .color(color), _) = item.ops[0], color.alpha == 1 else { return nil }
        var rect = CGRect.zero
        return path.isRect(&rect) ? rect : nil
    }

    /// Under a camera, the plane in the world a solid rect stands on, placed by `place`, where it holds the whole
    /// picture: its four corners in front of the camera's near plane, so the clipper cuts none of it away, and the
    /// picture inside the four seen. A rect so placed hides all that lies behind its plane, and what lies on it
    /// painted before it. Nil where it holds less.
    package func cover(_ rect: CGRect, at place: Transform3) -> Plane? {
        guard let camera else { return nil }
        let local = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
        let m = world * place
        var seen: [SIMD2<Double>] = []
        for p in local {
            let h = m.homogeneous(Point3(Double(p.x), Double(p.y), 0))
            // In front of the eye, and no nearer than `near`: the depth reversed, 1 at the near plane.
            guard h.w > 1e-9, h.z / h.w <= 1 + 1e-9 else { return nil }
            seen.append(SIMD2(h.x / h.w, h.y / h.w))
        }
        // The picture's corners each on the inner side of all four edges, the quad seen being convex.
        var turn = 0.0
        for k in 0 ..< 4 {
            let a = seen[k], b = seen[(k + 1) % 4], c = seen[(k + 2) % 4]
            turn += (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
        }
        guard abs(turn) > 1e-9 else { return nil }
        let w = Double(pixels.width), h = Double(pixels.height)
        for corner in [SIMD2(0, 0), SIMD2(w, 0), SIMD2(w, h), SIMD2(0, h)] {
            for k in 0 ..< 4 {
                let a = seen[k], b = seen[(k + 1) % 4]
                let cross = (b.x - a.x) * (corner.y - a.y) - (b.y - a.y) * (corner.x - a.x)
                if cross * turn < -1e-6 * (w + h) * (w + h) { return nil }
            }
        }
        let inWorld = (space ?? .frame(height: height)) * place
        let corners = local.prefix(3).map { inWorld.moved(Point3(Double($0.x), Double($0.y), 0)) }
        guard let plane = Plane(through: corners[0], corners[1], corners[2]), abs(plane.distance(to: camera.eye)) > 1e-9 else { return nil }
        return plane
    }

    /// The groups in the order they are painted, less what a cover hides (`cover(_:at:)`): the last item painted
    /// that covers, with `rect` saying where an item paints a solid rect and `extent` where each stands. Gone are
    /// the items before it in its own group, every group wholly behind its plane, and every group wholly behind it
    /// or on it that is painted before it. A group with an item whose extent is not known, or reaches without end,
    /// is kept; an item that reaches nothing paints nothing, and says nothing of its group.
    package func unhidden(_ groups: [[Int]], rect: (Item) -> (rect: CGRect, place: Transform3)?, extent: (Item) -> (place: Transform3, box: CGRect)?) -> [[Int]] {
        unhidden(groups, rect: rect, reaching: { item in
            guard let (place, box) = extent(item) else { return nil }
            if box.isInfinite { return (place, nil) }
            return (place, Self.holdsSurface(item.ops) ? Self.corners(of: item) : Self.corners(of: box))
        })
    }

    /// The same, with where each item stands told as its place and the points it reaches in its own space: nil
    /// points for an item that reaches without end.
    package func unhidden(_ groups: [[Int]], rect: (Item) -> (rect: CGRect, place: Transform3)?, reaching: (Item) -> (place: Transform3, corners: [Point3]?)?) -> [[Int]] {
        guard let camera else { return groups }
        var found: (group: Int, at: Int, plane: Plane)?
        search: for g in groups.indices.reversed() {
            for k in groups[g].indices.reversed() {
                if let solid = rect(items[groups[g][k]]), let plane = cover(solid.rect, at: solid.place) {
                    found = (g, k, plane)
                    break search
                }
            }
        }
        guard let found else { return groups }
        let eye = found.plane.distance(to: camera.eye)
        let side: Double = eye > 0 ? 1 : -1
        let slack = 1e-6 * abs(eye)
        let inWorld = space ?? .frame(height: height)
        var out: [[Int]] = []
        for (g, group) in groups.enumerated() {
            if g == found.group {
                out.append(Array(group[found.at...]))
                continue
            }
            // The farthest toward the eye any corner of the group stands from the cover's plane.
            var nearest = -Double.infinity
            for i in group {
                guard let (place, reached) = reaching(items[i]), let corners = reached else { nearest = .infinity; break }
                let m = inWorld * place
                for p in corners {
                    nearest = max(nearest, side * found.plane.distance(to: m.moved(p)))
                }
            }
            if nearest < -slack || (nearest <= slack && g < found.group) { continue }
            out.append(group)
        }
        return out
    }

    /// Whether an item is wholly opaque: direct, at an opacity of 1, with no shadow, and its every mark opaque
    /// (`opaque(_:)` of its operations). Under a camera such an item is painted before anything that is not.
    package static func opaque(_ item: Item) -> Bool {
        guard item.opacity >= 1, (item.shadow?.color.w ?? 0) <= 0, case .direct = item.route else { return false }
        return opaque(item.ops)
    }

    /// Whether every mark is a solid color at an alpha of 1. A gradient or a picture counts as not opaque without
    /// its stops or its pixels being read: the test only orders, and a wrong no costs nothing that is seen.
    package static func opaque(_ ops: [PaintOp]) -> Bool {
        ops.allSatisfy { op in
            switch op {
            case let .fill(_, _, .color(color), _), let .stroke(_, _, .color(color), _, _): return color.alpha >= 1
            case let .surface(_, paint): return paint.color.alpha >= 1
            default: return false
            }
        }
    }

    /// Whether two items are drawn inside the same masks, under the same scissor: one after the other, they are
    /// one run under one set of masks.
    package static func sameClips(_ a: Item, _ b: Item) -> Bool {
        a.clips.count == b.clips.count && a.scissor == b.scissor
            && (a.clips.isEmpty || (a.clipMoment == b.clipMoment && a.clipSpace == b.clipSpace
                && zip(a.clips, b.clips).allSatisfy { $0.shape == $1.shape && $0.width == $1.width }))
    }

    /// How many items go by each route.
    package var routes: (direct: Int, layered: Int) {
        var out = (direct: 0, layered: 0)
        for item in items {
            switch item.route {
            case .direct: out.direct += 1
            case .layered, .glow: out.layered += 1
            }
        }
        return out
    }
}
