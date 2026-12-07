import CoreGraphics
import Foundation
import LivenEngine
import simd

/// Where everything of a scene stands at one time, by its address in the scene file: what an editor hit-tests,
/// outlines and snaps against. It is read from the same poses the drawing is painted from and changes nothing in it.
///
/// `items` holds the groups first, in the order the scene keeps them (by name), and then the shapes in draw order,
/// so a later shape is drawn over an earlier one. An item's `parent` and `use` are indices into `items`.
public struct SceneLayout {
    public let width: Double, height: Double
    public let time: Double
    public let items: [Item]
    /// Where the `at` of a thing in no group is measured from. The frame's own corner for a scene; for a cast member drawn
    /// alone, where the cast member's origin stands in the frame, since its shapes are written in the cast member's space.
    public let origin: Origin
    /// The order the frame at `time` draws its shapes in, as indices into `items`, back to front: given where a
    /// `frame.z` puts the shapes in an order of their own, nil where they are drawn in the order of `items`.
    public let drawOrder: [Int]?
    /// The camera the frame at `time` is seen by; nil where the movie states none there, and the picture is flat.
    public var camera: Camera? = nil
    /// Under a camera, how it sees the picture plane, the world's z = 0, where a thing that says nothing of its
    /// standing lies: the frame's coordinates on that plane to the picture in the frame's coordinates, to be
    /// divided by w. Nil with no camera.
    public var seen: Transform3? = nil

    /// A point of the picture on the picture plane, in the frame's coordinates: where a new thing is put down under
    /// the pointer. The point itself with no camera; nil where the camera's ray through it misses the plane.
    public func inPlane(x: Double, y: Double) -> (x: Double, y: Double)? {
        guard let seen else { return (x, y) }
        return SceneLayout.back(seen, x, y)
    }

    /// A point of a plane, in the frame's coordinates, on the picture as `seen` shows it.
    public func onPicture(x: Double, y: Double) -> (x: Double, y: Double) {
        guard let seen else { return (x, y) }
        return SceneLayout.forth(seen, x, y)
    }

    /// The point of the plane z = 0 that `seen` shows at a point of the picture: the camera's ray through the point
    /// met with the plane, worked out as the inverse of the plane's map to the picture. Nil where the ray runs
    /// beside the plane or meets it behind the eye.
    static func back(_ seen: Transform3, _ x: Double, _ y: Double) -> (x: Double, y: Double)? {
        let c = seen.matrix.columns
        let h = simd_double3x3(columns: (SIMD3(c.0.x, c.0.y, c.0.w), SIMD3(c.1.x, c.1.y, c.1.w), SIMD3(c.3.x, c.3.y, c.3.w)))
        let det = h.determinant
        guard det != 0, det.isFinite else { return nil }
        let q = h.inverse * SIMD3(x, y, 1)
        guard q.z != 0 else { return nil }
        let px = q.x / q.z, py = q.y / q.z
        guard px.isFinite, py.isFinite, c.0.w * px + c.1.w * py + c.3.w > 0 else { return nil }
        return (px, py)
    }

    /// The point of the picture `seen` shows a point of the plane z = 0 at.
    static func forth(_ seen: Transform3, _ x: Double, _ y: Double) -> (x: Double, y: Double) {
        let h = seen.homogeneous(Point3(x, y, 0))
        guard h.w != 0 else { return (x, y) }
        return (h.x / h.w, h.y / h.w)
    }

    /// Which copy a thing is of its own `each`: `index` from 0, of `count`. Every copy keeps the address of the
    /// entry the file writes, so an edit to one is an edit to all.
    public struct Copy: Equatable {
        public let index: Int
        public let count: Int
        /// For a copy over a list, the name it goes by: its row's first field written out, or its item.
        public let label: String?

        public init(index: Int, count: Int, label: String? = nil) {
            self.index = index
            self.count = count
            self.label = label
        }
    }

    /// A rect turned about its center, in frame pixels from the top left: `tilt` is degrees, clockwise on screen.
    /// Where a skew, a true scale, a pivot or an uneven group is in play, `affine` is the box's whole transform: it
    /// takes a point of the box, about its center, to the frame. `w` and `h` are then the box's own, before it, and
    /// `x`, `y` and `tilt` where it puts the center and the box's first axis.
    ///
    /// Under a camera all of that is said on the thing's own plane, in the frame's coordinates, as it is with none,
    /// and `seen` carries the plane to the picture: `corners` and `contains(x:y:)` answer on the picture, where
    /// the thing is drawn and the pointer is, and `frame`, `box` and `pivotInFrame` on the plane, where an edit is
    /// written.
    public struct Outline: Equatable {
        public var x: Double, y: Double, w: Double, h: Double, tilt: Double
        /// The box's frame matrix; nil for a box placed by its center and tilt alone.
        public var affine: CGAffineTransform? = nil
        /// The pivot's point in the box, in px from its center: where its `at` stands. Zero with none.
        public var pivot = CGPoint.zero
        /// Under a camera, the thing's plane in the frame's coordinates to the picture in the frame's coordinates,
        /// to be divided by w. Nil with no camera.
        public var seen: Transform3? = nil
        /// Under a camera, the same for the plane the thing's `at` moves in: the plane of what it is in, at the
        /// thing's depth. It is `seen` but for a thing turned by its own `plane` or to face the camera, whose `at`
        /// is still written in the space of what it is in. Nil with no camera.
        public var moves: Transform3? = nil

        public init(x: Double, y: Double, w: Double, h: Double, tilt: Double, affine: CGAffineTransform? = nil, pivot: CGPoint = .zero) {
            self.x = x; self.y = y; self.w = w; self.h = h; self.tilt = tilt; self.affine = affine; self.pivot = pivot
        }

        /// A point of the box, about its center, in the frame.
        public func frame(_ x: Double, _ y: Double) -> (x: Double, y: Double) {
            if let affine {
                let q = CGPoint(x: x, y: y).applying(affine)
                return (Double(q.x), Double(q.y))
            }
            let r = tilt * .pi / 180, c = cos(r), s = sin(r)
            return (self.x + x * c - y * s, self.y + x * s + y * c)
        }

        /// A point of the frame in the box, about its center.
        public func box(_ x: Double, _ y: Double) -> (x: Double, y: Double) {
            if let affine {
                let q = CGPoint(x: x, y: y).applying(affine.inverted())
                return (Double(q.x), Double(q.y))
            }
            let r = -tilt * .pi / 180
            let dx = x - self.x, dy = y - self.y
            return (dx * cos(r) - dy * sin(r), dx * sin(r) + dy * cos(r))
        }

        /// Where the pivot stands in the frame, on the thing's plane: the point its `at` places.
        public var pivotInFrame: (x: Double, y: Double) { frame(Double(pivot.x), Double(pivot.y)) }

        /// The four corners on the thing's plane, in the frame's coordinates, from the top left going clockwise as
        /// the unturned rect has them. They are `corners` with no camera.
        public var planeCorners: [(x: Double, y: Double)] {
            if affine != nil { return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)].map { frame($0.0, $0.1) } }
            let r = tilt * .pi / 180, c = cos(r), s = sin(r)
            return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)].map { p in
                (x + p.0 * c - p.1 * s, y + p.0 * s + p.1 * c)
            }
        }

        /// The four corners where the picture shows them, in the frame's coordinates, in `planeCorners`' order:
        /// under a camera a quad, which need be no rect.
        public var corners: [(x: Double, y: Double)] {
            guard let seen else { return planeCorners }
            return planeCorners.map { SceneLayout.forth(seen, $0.x, $0.y) }
        }

        /// A point of the thing's plane, in the frame's coordinates, where the picture shows it.
        public func onPicture(x: Double, y: Double) -> (x: Double, y: Double) {
            guard let seen else { return (x, y) }
            return SceneLayout.forth(seen, x, y)
        }

        /// A point of the picture on the thing's plane, in the frame's coordinates: the camera's ray through the
        /// point met with the plane. Nil where the ray misses the plane or meets it behind the eye. With no camera
        /// it gives the point back.
        public func inPlane(x: Double, y: Double) -> (x: Double, y: Double)? {
            guard let seen else { return (x, y) }
            return SceneLayout.back(seen, x, y)
        }

        /// A point of the picture on the plane the thing's `at` moves in, in the frame's coordinates: what a drag
        /// that moves the thing reads, so the thing follows the pointer. `inPlane` but for a thing turned by its
        /// own `plane` or to face the camera.
        public func inMovePlane(x: Double, y: Double) -> (x: Double, y: Double)? {
            guard let moves else { return inPlane(x: x, y: y) }
            return SceneLayout.back(moves, x, y)
        }

        /// This outline for a drag that takes the thing up at a point of the picture where `held` is seen, a shape
        /// in it or the thing itself: its `moves` set off to pass through the point taken up, on `held`'s plane,
        /// so `inMovePlane` reads the drag where the pointer has hold of the thing and that point stays under the
        /// pointer however far it stands from the thing's `at`. As it is with no camera, and where the point is on
        /// no plane.
        public func taken(x: Double, y: Double, on held: Outline) -> Outline {
            guard let moves, let seen = held.seen, let back = moves.inverse, let q = held.inPlane(x: x, y: y) else { return self }
            let h = back.matrix * (seen.matrix * SIMD4(q.x, q.y, 0, 1))
            guard h.w != 0, (h.z / h.w).isFinite else { return self }
            var out = self
            out.moves = moves * .move(Direction3(0, 0, h.z / h.w))
            return out
        }

        /// Whether a point of the picture is inside it: inside the quad the picture shows under a camera.
        public func contains(x px: Double, y py: Double) -> Bool {
            if seen != nil {
                guard let q = inPlane(x: px, y: py) else { return false }
                var flat = self
                flat.seen = nil
                return flat.contains(x: q.x, y: q.y)
            }
            if affine != nil {
                let l = box(px, py)
                return abs(l.x) <= w / 2 && abs(l.y) <= h / 2
            }
            let r = -tilt * .pi / 180
            let dx = px - x, dy = py - y
            let lx = dx * cos(r) - dy * sin(r), ly = dx * sin(r) + dy * cos(r)
            return abs(lx) <= w / 2 && abs(ly) <= h / 2
        }
    }

    /// What holds one part of a thing's place now: its own keys (`at` or `corner`, `size`, `tilt`), or the move
    /// that last set it, which it stands at the end of.
    public enum Holder: Equatable {
        case rest
        /// The move's place among the thing's moves, and where the file writes it; nil for a cast member file's shape.
        case move(index: Int, address: SceneFile.Address?)
        /// A move a `go` made: the state it takes the thing to, and where the file writes the `go`.
        case state(name: String, go: SceneFile.Address)
    }

    /// The keys that hold a thing's place, its size and its tilt, while it stands still.
    public struct Holders: Equatable {
        public var place: Holder, size: Holder, tilt: Holder
    }

    /// Where a group's origin stands in the frame, through the groups it is in: the point its children's `at` is
    /// measured from, the scale they are drawn at, and the turn their places take.
    public struct Origin: Equatable {
        public var x: Double, y: Double, scale: Double, tilt: Double
        /// The group's whole frame matrix, where it is no similarity (uneven, flipped or skewed): it takes a point of
        /// the group's space to the frame. Nil where `scale` and `tilt` carry it.
        public var affine: CGAffineTransform? = nil

        public init(x: Double, y: Double, scale: Double, tilt: Double, affine: CGAffineTransform? = nil) {
            self.x = x; self.y = y; self.scale = scale; self.tilt = tilt; self.affine = affine
        }

        /// The frame's identity: what a thing in no group is placed in.
        public static let frame = Origin(x: 0, y: 0, scale: 1, tilt: 0)
    }

    public struct Item {
        public enum Kind: Equatable {
            /// A shape, by its kind's name.
            case shape(String)
            /// A `[group.<name>]`.
            case group(String)
            /// The group a cast member's use made: the group's name and the cast member's.
            case castMember(group: String, castMember: String)
        }
        public let kind: Kind
        /// Where the scene file writes it: `shape[7]`, `group.cable`, `shape[12]` for a cast member's use. Nil for a shape a
        /// cast member file holds; such a shape's `use` says which entry of the scene placed it.
        public let address: SceneFile.Address?
        /// The group it is in, as an index into `items`.
        public let parent: Int?
        /// For a shape a cast member file holds, the cast member's use it belongs to, as an index into `items`.
        public let use: Int?
        /// Where it stands in the frame, through its groups. A group's is the box about what of it is drawn, in the
        /// group's own turn. Nil while it is not in the frame, or for a group nothing of which is drawn.
        public let outline: Outline?
        /// Whether it is drawn and not wholly clear at this time: in the frame, not hidden, not dark in a blink, with
        /// a typed character showing. A group is drawn when anything in it is.
        public let drawn: Bool
        /// What holds its place by its own acts; nil while one of them has it in motion. Whether a group it is in is
        /// in motion is that group's `holders`, and `isStill` asks both.
        public let holders: Holders?
        /// For a group, where its origin stands in the frame; nil for a shape, or while it is not in the frame.
        public let origin: Origin?
        /// Whether it says `hide = true`, or a group it is in does: it keeps its place, and is not drawn.
        public var hidden = false
        /// Whether it says `lock = true`, or a group it is in does: the app does not pick or drag it.
        public var locked = false
        /// Which copy it is of its own `each`; nil for a thing with none. Every copy has the written address.
        public var copy: Copy? = nil
        /// Whether it, or a group it is in, came from an `each`.
        public var copied = false
        /// Each key its `frame` works out in each frame, mapped to whether the formula reads `pose`: a drag writes
        /// the resting key only where it does.
        public var framed: [String: Bool] = [:]
    }

    /// The same layout, said of another time: what a quiet span's kept layout is for each time in it.
    func at(time t: Double) -> SceneLayout {
        SceneLayout(width: width, height: height, time: t, items: items, origin: origin, drawOrder: drawOrder, camera: camera, seen: seen)
    }

    /// The item the scene file writes at `address`.
    public func index(of address: SceneFile.Address) -> Int? { items.firstIndex { $0.address == address } }

    /// Every item at `address`, in item order: the copies of a thing the file writes once, the first of them first.
    public func indices(of address: SceneFile.Address) -> [Int] { items.indices.filter { items[$0].address == address } }

    /// Whether neither the item nor any group it is in is in motion.
    public func isStill(_ i: Int) -> Bool {
        var at: Int? = i
        while let j = at {
            if items[j].holders == nil { return false }
            at = items[j].parent
        }
        return true
    }
}

extension Scene {
    /// Where the shape the file writes at `address` stands at rest, before any act moves it: its box's center, size
    /// and tilt as its own keys give them, with an `on` resolved, in the space it is written in, which is the frame's
    /// for a shape in no group. A pivot or a skew places the box through its whole placement, so this is its center,
    /// not its `at`. Nil for anything that is no shape of the file.
    public func rest(at address: SceneFile.Address) -> SceneLayout.Outline? {
        actors.first { $0.address == address }.map { a in
            guard a.pivot != nil || a.skewX != 0 || a.skewY != 0 else { return SceneLayout.Outline(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt) }
            let pivot = a.pivot?.resolve(w: a.w, h: a.h) ?? (x: 0, y: 0)
            let m = Scene.placement(Pose(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt, skewX: a.skewX, skewY: a.skewY, px: pivot.x, py: pivot.y), group: false)
            return SceneLayout.Outline(x: Double(m.tx), y: Double(m.ty), w: a.w, h: a.h, tilt: a.tilt, affine: m, pivot: CGPoint(x: pivot.x, y: pivot.y))
        }
    }

    /// The outline a shape's pose in the frame gives: its center and tilt where it is plain, its whole matrix where not.
    func outline(of p: Pose) -> SceneLayout.Outline {
        guard !p.isPlain else { return SceneLayout.Outline(x: p.x, y: p.y, w: p.w, h: p.h, tilt: p.tilt) }
        let m = p.frameMatrix(group: false)
        return SceneLayout.Outline(x: Double(m.tx), y: Double(m.ty), w: p.w, h: p.h, tilt: atan2(Double(m.b), Double(m.a)) * 180 / .pi, affine: m, pivot: CGPoint(x: p.px, y: p.py))
    }

    /// Where every shape and group stands at `t`.
    public func layout(at t: Double) -> SceneLayout {
        // A movie read is the same at a time however often it is asked, once any simulation is worked out, and the
        // same at every time of one quiet span: the last layout is kept, so a host that asks again anywhere in the
        // span it is showing pays for it once. A time inside a stir shares its layout with no other time.
        let settled = !needsBake
        let span = changeSpans.span(at: t)
        if settled {
            layoutLock.lock()
            let known = layoutKept
            layoutLock.unlock()
            if let known {
                if known.t == t.bitPattern { return known.layout }
                if let span, known.span == span { return known.layout.at(time: t) }
            }
        }
        // Every shape asks where the groups above it stand: each is worked out once (`PoseMemo`), as in a paint.
        let layout = PoseMemo.during { FrameLetMemo.during(keepsFrames) { measured(at: t) } }
        if settled {
            layoutLock.lock()
            layoutKept = (span, t.bitPattern, layout)
            layoutLock.unlock()
        }
        return layout
    }

    private func measured(at t: Double) -> SceneLayout {
        layoutLock.lock()
        layoutMeasures += 1
        layoutLock.unlock()
        var items: [SceneLayout.Item] = []
        // Under a camera each outline says how the camera sees its plane; with none nothing is asked.
        let camera = camera(at: t)
        let picture = camera.map { Scene.picture($0, width: env.width, height: env.height) }
        let pictureSeen = picture.map { $0 * Transform3.frame(height: env.height) }
        func seen(_ outline: SceneLayout.Outline?, _ x: Target) -> SceneLayout.Outline? {
            guard var o = outline, let camera, let picture else { return outline }
            let s = self.seen(x, at: t, camera: camera, picture: picture)
            o.seen = s.plane
            o.moves = s.moves
            return o
        }

        // A cast member drawn alone: its shapes are the file's, in no group a file writes, measured from the cast member's origin.
        if env.alone != nil, let use = groups.firstIndex(where: { $0.castMember != nil }) {
            for (n, a) in actors.enumerated() {
                var outline: SceneLayout.Outline?
                var drawn = false
                if let (p, _) = framePose(a, t) {
                    outline = seen(self.outline(of: p), .shape(n))
                    drawn = !hidden(a) && p.alpha > 0 && !dark(a, t) && typed(a, t) != 0
                }
                items.append(SceneLayout.Item(
                    kind: .shape(a.kind), address: a.address, parent: nil, use: nil,
                    outline: outline, drawn: drawn, holders: holders(a, t), origin: nil, hidden: hidden(a), locked: locked(a), copy: a.copy, copied: copied(a), framed: a.frame.mapValues(Scene.chainReadsPose)))
            }
            let g = groups[use]
            return SceneLayout(width: env.width, height: env.height, time: t, items: items, origin: SceneLayout.Origin(x: g.x, y: g.y, scale: g.w, tilt: g.tilt), drawOrder: drawOrder(at: t),
                               camera: camera, seen: pictureSeen)
        }

        // The shapes first, since a group's outline is made from what of it is drawn.
        var shapeItems: [SceneLayout.Item] = []
        // What each group hands down to everything in it, itself counted, worked out once a group and not once for
        // each shape under it: whether it is hidden, locked or a copy, and the cast member's use it is or is in.
        struct Handed { var hidden: Bool, locked: Bool, copied: Bool, use: Int? }
        var handedDown = [Handed?](repeating: nil, count: groups.count)
        func handed(_ i: Int) -> Handed {
            if let known = handedDown[i] { return known }
            let up = groups[i].parent.map(handed)
            let h = Handed(hidden: groups[i].hide || up?.hidden == true, locked: groups[i].lock || up?.locked == true,
                           copied: groups[i].copy != nil || up?.copied == true, use: groups[i].castMember != nil ? i : up?.use)
            handedDown[i] = h
            return h
        }
        shapeItems.reserveCapacity(actors.count)
        for (n, a) in actors.enumerated() {
            var outline: SceneLayout.Outline?
            var drawn = false
            let up = a.parent.map(handed)
            let hidden = a.hide || up?.hidden == true
            if let (p, _) = framePose(a, t) {
                outline = seen(self.outline(of: p), .shape(n))
                drawn = !hidden && p.alpha > 0 && !dark(a, t) && typed(a, t) != 0
            }
            // A shape the cast member file wrote is its use's, in a part of it or in the use itself; a scene's own shape is
            // the scene's, held in a part or a slot of a use or not.
            shapeItems.append(SceneLayout.Item(
                kind: .shape(a.kind), address: a.address, parent: a.parent, use: a.ofCastMember ? up?.use : nil,
                outline: outline, drawn: drawn, holders: holders(a, t), origin: nil, hidden: hidden, locked: a.lock || up?.locked == true, copy: a.copy,
                copied: a.copy != nil || up?.copied == true, framed: a.frame.isEmpty ? [:] : a.frame.mapValues(Scene.chainReadsPose)))
        }

        // Each group's own space, and the box in it about every drawn shape at any depth below the group: one walk
        // up from each shape through the groups above it, so a movie of many groups costs each shape its depth and
        // not the number of groups.
        struct Reach {
            var pose: Pose
            var affine: CGAffineTransform?
            var back = CGAffineTransform.identity
            var c = 1.0, s = 0.0
            var lo = (x: Double.infinity, y: Double.infinity), hi = (x: -Double.infinity, y: -Double.infinity)
            var drawn = false
        }
        var reaches: [Reach?] = groups.map { g in
            guard let (p, _) = framePose(g, t) else { return nil }
            var reach = Reach(pose: p, affine: Scene.similarity(p) ? nil : p.frameMatrix(group: true))
            if let affine = reach.affine { reach.back = affine.inverted() }
            let r = -p.tilt * .pi / 180
            reach.c = cos(r); reach.s = sin(r)
            return reach
        }
        let above = groups.map(\.parent)
        // Under a camera a shape may stand on another plane than a group above it, a wall in a room: the group's
        // box is then about where the camera's rays through the shape's seen corners meet the group's own plane,
        // so the group's outline holds what the picture shows of it.
        let deep = camera != nil && standings.any
        var groupSeen = [Transform3??](repeating: nil, count: deep ? groups.count : 0)
        func seenPlane(ofGroup i: Int) -> Transform3? {
            if let known = groupSeen[i] { return known }
            let s = camera.flatMap { c in picture.map { self.seen(.group(i), at: t, camera: c, picture: $0).plane } }
            groupSeen[i] = .some(s)
            return s
        }
        for n in actors.indices where shapeItems[n].drawn {
            let flat = shapeItems[n].outline!.planeCorners
            let shown = deep ? shapeItems[n].outline!.corners : flat
            let plane = deep ? self.plane(of: .shape(n)) : Scene.picturePlane
            var up = shapeItems[n].parent
            while let i = up {
                up = above[i]
                guard var reach = reaches[i] else { continue }
                reaches[i] = nil
                var corners = flat
                if deep, self.plane(of: .group(i)) != plane {
                    corners = seenPlane(ofGroup: i).map { s in shown.compactMap { SceneLayout.back(s, $0.x, $0.y) } } ?? []
                }
                for q in corners {
                    let lx: Double, ly: Double
                    if reach.affine != nil {
                        // An uneven group's outline is the box about what it draws in its own space, through its matrix.
                        let l = CGPoint(x: q.x, y: q.y).applying(reach.back)
                        lx = Double(l.x); ly = Double(l.y)
                    } else {
                        // Its corners taken into the group's turn.
                        let dx = q.x - reach.pose.x, dy = q.y - reach.pose.y
                        lx = dx * reach.c - dy * reach.s; ly = dx * reach.s + dy * reach.c
                    }
                    reach.lo = (min(reach.lo.x, lx), min(reach.lo.y, ly))
                    reach.hi = (max(reach.hi.x, lx), max(reach.hi.y, ly))
                }
                if !corners.isEmpty { reach.drawn = true }
                reaches[i] = reach
            }
        }
        for (i, g) in groups.enumerated() {
            var outline: SceneLayout.Outline?
            var drawn = false
            var origin: SceneLayout.Origin?
            if let reach = reaches[i] {
                let p = reach.pose, lo = reach.lo, hi = reach.hi
                drawn = reach.drawn
                origin = SceneLayout.Origin(x: p.x, y: p.y, scale: p.w, tilt: p.tilt, affine: reach.affine)
                if let affine = reach.affine {
                    if drawn {
                        let m = CGAffineTransform(translationX: (lo.x + hi.x) / 2, y: (lo.y + hi.y) / 2).concatenating(affine)
                        outline = SceneLayout.Outline(x: Double(m.tx), y: Double(m.ty), w: hi.x - lo.x, h: hi.y - lo.y, tilt: atan2(Double(m.b), Double(m.a)) * 180 / .pi, affine: m)
                    }
                    let kind: SceneLayout.Item.Kind = g.castMember.map { .castMember(group: g.name, castMember: $0) } ?? .group(g.name)
                    items.append(SceneLayout.Item(kind: kind, address: g.address, parent: g.parent, use: nil, outline: seen(outline, .group(i)), drawn: drawn, holders: holders(g, t), origin: origin,
                                                  hidden: handed(i).hidden, locked: handed(i).locked, framed: g.frame.mapValues(Scene.chainReadsPose)))
                    continue
                }
                if drawn {
                    let mx = (lo.x + hi.x) / 2, my = (lo.y + hi.y) / 2
                    let back = p.tilt * .pi / 180
                    outline = SceneLayout.Outline(
                        x: p.x + mx * cos(back) - my * sin(back), y: p.y + mx * sin(back) + my * cos(back),
                        w: hi.x - lo.x, h: hi.y - lo.y, tilt: p.tilt)
                }
            }
            let kind: SceneLayout.Item.Kind = g.castMember.map { .castMember(group: g.name, castMember: $0) } ?? .group(g.name)
            items.append(SceneLayout.Item(kind: kind, address: g.address, parent: g.parent, use: nil, outline: seen(outline, .group(i)), drawn: drawn, holders: holders(g, t), origin: origin,
                                          hidden: handed(i).hidden, locked: handed(i).locked, copy: g.copy, copied: handed(i).copied, framed: g.frame.mapValues(Scene.chainReadsPose)))
        }
        // The shape items follow the groups', so an actor's item is its index past them.
        let base = items.count
        items += shapeItems
        return SceneLayout(width: env.width, height: env.height, time: t, items: items, origin: .frame, drawOrder: drawOrder(at: t)?.map { base + $0 },
                           camera: camera, seen: pictureSeen)
    }

    /// Whether an actor is in the group `g`, at any depth.
    func within(_ a: Actor, _ g: Int) -> Bool {
        var up = a.parent
        while let i = up {
            if i == g { return true }
            up = groups[i].parent
        }
        return false
    }

    /// What holds an actor's place, size and tilt for a gesture at `t`, or nil where the gesture is refused. A simulated
    /// thing from its handover to its `until` is where the simulation has it, so its place is held by what held it
    /// then, and its size and tilt, which its acts still own, by what holds them at `t`; nil if an act is under way at
    /// either moment. Let go, it is its acts' again, held by what holds it at `t`.
    func holders(_ a: Actor, _ t: Double) -> SceneLayout.Holders? {
        if let i = a.simulation {
            let handover = handoverTime(of: i)
            if t >= handover, !letGo(i, at: t) {
                guard let then = actsHolders(a, handover), let now = actsHolders(a, t) else { return nil }
                return SceneLayout.Holders(place: then.place, size: now.size, tilt: now.tilt)
            }
        }
        return actsHolders(a, t)
    }

    /// What holds an actor's place at `t` by its own acts, or nil while one of them is under way. The windows are
    /// the ones `pose` moves it in: a flight to its landing, an appearance until it has grown to its size, and each
    /// move, tuck and exit from its start to its end. `now` is the scene's time; the acts are read on the thing's
    /// own, which its clocks give, as `pose` reads them.
    func actsHolders(_ a: Actor, _ now: Double) -> SceneLayout.Holders? {
        let t = ownTime(a, now)
        switch a.enter {
        case .still: break
        case .fly(let e): if t >= e.land - e.flight && t < e.land { return nil }
        case .appear(let e): if t >= e.at + e.dur * 0.3 && t < e.at + e.dur * 1.2 { return nil }
        }
        var h = SceneLayout.Holders(place: .rest, size: .rest, tilt: .rest)
        var k = 0
        for m in a.moves {
            let leave = m.at + a.index * m.stagger
            let holder: SceneLayout.Holder
            if let use = m.state { holder = .state(name: use.state, go: use.address) } else { holder = .move(index: k, address: m.address); k += 1 }
            if t <= leave { continue }
            if t < leave + m.dur { return nil }
            if m.to != nil || m.along != nil { h.place = holder }
            if m.size != nil || m.scale != nil || m.stretch != nil || m.scaleTo != nil { h.size = holder }
            h.tilt = holder
        }
        if let k = a.tuck {
            let leave = k.at + a.index * k.stagger
            if t > leave && t < leave + k.dur { return nil }
        }
        if let e = a.exit, t > e.at && t < e.at + e.dur { return nil }
        return h
    }
}
