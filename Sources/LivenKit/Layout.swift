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
    /// Where the `at` of a thing in no group is measured from. The frame's own corner for a scene; for a prop drawn
    /// alone, where the prop's origin stands in the frame, since its shapes are written in the prop's space.
    public let origin: Origin

    /// A rect turned about its centre, in frame pixels from the top left: `tilt` is degrees, clockwise on screen.
    public struct Outline: Equatable {
        public var x: Double, y: Double, w: Double, h: Double, tilt: Double

        public init(x: Double, y: Double, w: Double, h: Double, tilt: Double) {
            self.x = x; self.y = y; self.w = w; self.h = h; self.tilt = tilt
        }

        /// The four corners in the frame, from the top left going clockwise as the unturned rect has them.
        public var corners: [(x: Double, y: Double)] {
            let r = tilt * .pi / 180, c = cos(r), s = sin(r)
            return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)].map { p in
                (x + p.0 * c - p.1 * s, y + p.0 * s + p.1 * c)
            }
        }

        /// Whether a point of the frame is inside it.
        public func contains(x px: Double, y py: Double) -> Bool {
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
        /// The move's place among the thing's moves, and where the file writes it; nil for a prop file's shape.
        case move(index: Int, address: SceneFile.Address?)
    }

    /// The keys that hold a thing's place, its size and its tilt, while it stands still.
    public struct Holders: Equatable {
        public var place: Holder, size: Holder, tilt: Holder
    }

    /// Where a group's origin stands in the frame, through the groups it is in: the point its children's `at` is
    /// measured from, the scale they are drawn at, and the turn their places take.
    public struct Origin: Equatable {
        public var x: Double, y: Double, scale: Double, tilt: Double

        public init(x: Double, y: Double, scale: Double, tilt: Double) {
            self.x = x; self.y = y; self.scale = scale; self.tilt = tilt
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
            /// The group a prop's use made: the group's name and the prop's.
            case prop(group: String, prop: String)
        }
        public let kind: Kind
        /// Where the scene file writes it: `shape[7]`, `group.cable`, `shape[12]` for a prop's use. Nil for a shape a
        /// prop file holds; such a shape's `use` says which entry of the scene placed it.
        public let address: SceneFile.Address?
        /// The group it is in, as an index into `items`.
        public let parent: Int?
        /// For a shape a prop file holds, the prop's use it belongs to, as an index into `items`.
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
    }

    /// The item the scene file writes at `address`.
    public func index(of address: SceneFile.Address) -> Int? { items.firstIndex { $0.address == address } }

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
    /// Where the shape the file writes at `address` stands at rest, before any act moves it: its centre, size and
    /// tilt as its own keys give them, with an `on` resolved, in the space it is written in, which is the frame's
    /// for a shape in no group. Nil for anything that is no shape of the file.
    public func rest(at address: SceneFile.Address) -> SceneLayout.Outline? {
        actors.first { $0.address == address }.map { SceneLayout.Outline(x: $0.x, y: $0.y, w: $0.w, h: $0.h, tilt: $0.tilt) }
    }

    /// Where every shape and group stands at `t`.
    public func layout(at t: Double) -> SceneLayout {
        var items: [SceneLayout.Item] = []

        // A prop drawn alone: its shapes are the file's, in no group a file writes, measured from the prop's origin.
        if env.alone != nil, let use = groups.firstIndex(where: { $0.prop != nil }) {
            for a in actors {
                var outline: SceneLayout.Outline?
                var drawn = false
                if let (p, _) = framePose(a, t) {
                    outline = SceneLayout.Outline(x: p.x, y: p.y, w: p.w, h: p.h, tilt: p.tilt)
                    drawn = !hidden(a) && p.alpha > 0 && !dark(a, t) && typed(a, t) != 0
                }
                items.append(SceneLayout.Item(
                    kind: .shape(a.kind), address: a.address, parent: nil, use: nil,
                    outline: outline, drawn: drawn, holders: holders(a, t), origin: nil, hidden: hidden(a), locked: locked(a)))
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
                outline = SceneLayout.Outline(x: p.x, y: p.y, w: p.w, h: p.h, tilt: p.tilt)
                drawn = !hidden(a) && p.alpha > 0 && !dark(a, t) && typed(a, t) != 0
            }
            let use = a.parent.flatMap { groups[$0].prop == nil ? nil : $0 }
            shapeItems.append(SceneLayout.Item(
                kind: .shape(a.kind), address: a.address, parent: a.parent, use: use,
                outline: outline, drawn: drawn, holders: holders(a, t), origin: nil, hidden: hidden(a), locked: locked(a)))
        }

        for (i, g) in groups.enumerated() {
            var outline: SceneLayout.Outline?
            var drawn = false
            var origin: SceneLayout.Origin?
            if let (p, _) = framePose(g, t) {
                origin = SceneLayout.Origin(x: p.x, y: p.y, scale: p.w, tilt: p.tilt)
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
            let kind: SceneLayout.Item.Kind = g.prop.map { .prop(group: g.name, prop: $0) } ?? .group(g.name)
            items.append(SceneLayout.Item(kind: kind, address: g.address, parent: g.parent, use: nil, outline: outline, drawn: drawn, holders: holders(g, t), origin: origin,
                                          hidden: hidden(g), locked: locked(g)))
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

    /// What holds an actor's place at `t` by its own acts, or nil while one of them is under way. The windows are
    /// the ones `pose` moves it in: a flight to its landing, an appearance until it has grown to its size, and each
    /// move, tuck and exit from its start to its end.
    func holders(_ a: Actor, _ t: Double) -> SceneLayout.Holders? {
        switch a.enter {
        case .still: break
        case .fly(let e): if t >= e.land - e.flight && t < e.land { return nil }
        case .appear(let e): if t >= e.at + e.dur * 0.3 && t < e.at + e.dur * 1.2 { return nil }
        }
        var h = SceneLayout.Holders(place: .rest, size: .rest, tilt: .rest)
        for (k, m) in a.moves.enumerated() {
            let leave = m.at + a.index * m.stagger
            if t <= leave { continue }
            if t < leave + m.dur { return nil }
            let holder = SceneLayout.Holder.move(index: k, address: m.address)
            if m.to != nil || m.along != nil { h.place = holder }
            if m.size != nil || m.scale != nil { h.size = holder }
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
