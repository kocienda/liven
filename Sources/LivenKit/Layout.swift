import CoreGraphics
import Foundation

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
    public struct Outline: Equatable {
        public var x: Double, y: Double, w: Double, h: Double, tilt: Double
        /// The box's frame matrix; nil for a box placed by its center and tilt alone.
        public var affine: CGAffineTransform? = nil
        /// The pivot's point in the box, in px from its center: where its `at` stands. Zero with none.
        public var pivot = CGPoint.zero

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

        /// Where the pivot stands in the frame: the point its `at` places.
        public var pivotInFrame: (x: Double, y: Double) { frame(Double(pivot.x), Double(pivot.y)) }

        /// The four corners in the frame, from the top left going clockwise as the unturned rect has them.
        public var corners: [(x: Double, y: Double)] {
            if affine != nil { return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)].map { frame($0.0, $0.1) } }
            let r = tilt * .pi / 180, c = cos(r), s = sin(r)
            return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)].map { p in
                (x + p.0 * c - p.1 * s, y + p.0 * s + p.1 * c)
            }
        }

        /// Whether a point of the frame is inside it.
        public func contains(x px: Double, y py: Double) -> Bool {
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
        // Every shape asks where the groups above it stand: each is worked out once (`PoseMemo`), as in a paint.
        PoseMemo.during { measured(at: t) }
    }

    private func measured(at t: Double) -> SceneLayout {
        var items: [SceneLayout.Item] = []

        // A cast member drawn alone: its shapes are the file's, in no group a file writes, measured from the cast member's origin.
        if env.alone != nil, let use = groups.firstIndex(where: { $0.castMember != nil }) {
            for a in actors {
                var outline: SceneLayout.Outline?
                var drawn = false
                if let (p, _) = framePose(a, t) {
                    outline = self.outline(of: p)
                    drawn = !hidden(a) && p.alpha > 0 && !dark(a, t) && typed(a, t) != 0
                }
                items.append(SceneLayout.Item(
                    kind: .shape(a.kind), address: a.address, parent: nil, use: nil,
                    outline: outline, drawn: drawn, holders: holders(a, t), origin: nil, hidden: hidden(a), locked: locked(a), copy: a.copy, copied: copied(a), framed: a.frame.mapValues(Scene.chainReadsPose)))
            }
            let g = groups[use]
            return SceneLayout(width: env.width, height: env.height, time: t, items: items, origin: SceneLayout.Origin(x: g.x, y: g.y, scale: g.w, tilt: g.tilt))
        }

        // The shapes first, since a group's outline is made from what of it is drawn.
        var shapeItems: [SceneLayout.Item] = []
        for a in actors {
            var outline: SceneLayout.Outline?
            var drawn = false
            if let (p, _) = framePose(a, t) {
                outline = self.outline(of: p)
                drawn = !hidden(a) && p.alpha > 0 && !dark(a, t) && typed(a, t) != 0
            }
            // A shape the cast member file wrote is its use's, in a part of it or in the use itself; a scene's own shape is
            // the scene's, held in a part or a slot of a use or not.
            var use = a.ofCastMember ? a.parent : nil
            while let g = use, groups[g].castMember == nil { use = groups[g].parent }
            shapeItems.append(SceneLayout.Item(
                kind: .shape(a.kind), address: a.address, parent: a.parent, use: use,
                outline: outline, drawn: drawn, holders: holders(a, t), origin: nil, hidden: hidden(a), locked: locked(a), copy: a.copy, copied: copied(a), framed: a.frame.mapValues(Scene.chainReadsPose)))
        }

        for (i, g) in groups.enumerated() {
            var outline: SceneLayout.Outline?
            var drawn = false
            var origin: SceneLayout.Origin?
            if let (p, _) = framePose(g, t) {
                let affine = Scene.similarity(p) ? nil : p.frameMatrix(group: true)
                origin = SceneLayout.Origin(x: p.x, y: p.y, scale: p.w, tilt: p.tilt, affine: affine)
                // An uneven group's outline is the box about what it draws in its own space, through its matrix.
                if let affine {
                    var lo = (x: Double.infinity, y: Double.infinity), hi = (x: -Double.infinity, y: -Double.infinity)
                    let back = affine.inverted()
                    for (n, a) in actors.enumerated() where shapeItems[n].drawn && within(a, i) {
                        for q in shapeItems[n].outline!.corners {
                            let l = CGPoint(x: q.x, y: q.y).applying(back)
                            lo = (min(lo.x, Double(l.x)), min(lo.y, Double(l.y)))
                            hi = (max(hi.x, Double(l.x)), max(hi.y, Double(l.y)))
                        }
                        drawn = true
                    }
                    if drawn {
                        let m = CGAffineTransform(translationX: (lo.x + hi.x) / 2, y: (lo.y + hi.y) / 2).concatenating(affine)
                        outline = SceneLayout.Outline(x: Double(m.tx), y: Double(m.ty), w: hi.x - lo.x, h: hi.y - lo.y, tilt: atan2(Double(m.b), Double(m.a)) * 180 / .pi, affine: m)
                    }
                    let kind: SceneLayout.Item.Kind = g.castMember.map { .castMember(group: g.name, castMember: $0) } ?? .group(g.name)
                    items.append(SceneLayout.Item(kind: kind, address: g.address, parent: g.parent, use: nil, outline: outline, drawn: drawn, holders: holders(g, t), origin: origin,
                                                  hidden: hidden(g), locked: locked(g), framed: g.frame.mapValues(Scene.chainReadsPose)))
                    continue
                }
                // Every drawn shape at any depth below the group, its corners taken into the group's turn.
                let r = -p.tilt * .pi / 180, c = cos(r), s = sin(r)
                var lo = (x: Double.infinity, y: Double.infinity), hi = (x: -Double.infinity, y: -Double.infinity)
                for (n, a) in actors.enumerated() where shapeItems[n].drawn && within(a, i) {
                    for q in shapeItems[n].outline!.corners {
                        let dx = q.x - p.x, dy = q.y - p.y
                        let lx = dx * c - dy * s, ly = dx * s + dy * c
                        lo = (min(lo.x, lx), min(lo.y, ly))
                        hi = (max(hi.x, lx), max(hi.y, ly))
                    }
                    drawn = true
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
            items.append(SceneLayout.Item(kind: kind, address: g.address, parent: g.parent, use: nil, outline: outline, drawn: drawn, holders: holders(g, t), origin: origin,
                                          hidden: hidden(g), locked: locked(g), copy: g.copy, copied: copied(g), framed: g.frame.mapValues(Scene.chainReadsPose)))
        }
        items += shapeItems
        return SceneLayout(width: env.width, height: env.height, time: t, items: items, origin: .frame)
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
