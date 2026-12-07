// What a drag on the canvas writes. A gesture is said in the frame (moved by so many pixels, sized to an outline,
// turned by so many degrees) and is written to the key that holds what was dragged, in that key's own terms: at rest,
// `at` or `corner`, `size` in the form the shape has, and `tilt`; for a thing standing at the end of a `move`, that
// move's `to`, `size` or `scale`, and `tilt`. A child of a group is written in the group's space, and a thing placed
// `on` a part as its offset from the part, which is what its `at` already is. A key a template gives is read from the
// template and written on the shape, never on the template. Places, sizes and degrees are written whole.
//
// A group has no size of its own: it is sized by its `scale` (or by its `fit`, for one fitted to a part), so it keeps
// its aspect, and it is scaled and turned about the middle of what it draws, which moves its origin with it.

import CoreGraphics
import Foundation
import LivenKit

/// A drag on the canvas, in the frame's pixels and degrees.
public enum Gesture: Equatable {
    /// Moved by this much.
    case move(dx: Double, dy: Double)
    /// Sized to this outline, from the one it had (its tilt is unchanged).
    case size(SceneLayout.Outline)
    /// Turned by this many degrees, clockwise on screen.
    case turn(by: Double)
    /// Skewed along its own width to this many degrees, its skew along its height kept: what the skew handle sets.
    case skew(x: Double)

    public var name: String {
        switch self {
        case .move: return "Move"
        case .size: return "Resize"
        case .turn: return "Rotate"
        case .skew: return "Skew"
        }
    }
}

/// The handles about a selected thing's outline: eight to size it, one off the top edge to turn it, and one beside
/// that to skew it.
public enum Handle: CaseIterable, Equatable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left, tilt, skew

    /// Where it sits on the unturned outline, from its center, in halves of the width and the height.
    var unit: (x: Double, y: Double) {
        switch self {
        case .topLeft: return (-1, -1)
        case .top, .tilt, .skew: return (0, -1)
        case .topRight: return (1, -1)
        case .right: return (1, 0)
        case .bottomRight: return (1, 1)
        case .bottom: return (0, 1)
        case .bottomLeft: return (-1, 1)
        case .left: return (-1, 0)
        }
    }

    public var isCorner: Bool { unit.x != 0 && unit.y != 0 }

    /// Whether the handle sizes the outline, as all but the tilt and skew handles do.
    public var sizes: Bool { self != .tilt && self != .skew }

    static func turned(_ x: Double, _ y: Double, by degrees: Double) -> (x: Double, y: Double) {
        let r = degrees * .pi / 180
        return (x * cos(r) - y * sin(r), x * sin(r) + y * cos(r))
    }

    /// Where the handle is in the frame; the tilt handle stands `lift` pixels above the top edge, and the skew
    /// handle as high, `lift` pixels to its right. A skewed or unevenly scaled box has its handles on its own edges,
    /// through its `affine`, so the skew handle leans with the skew it sets.
    public func point(on o: SceneLayout.Outline, lift: Double) -> (x: Double, y: Double) {
        let u = unit
        let local = (x: u.x * o.w / 2 + (self == .skew ? lift : 0), y: u.y * o.h / 2 - (sizes ? 0 : lift))
        if o.affine != nil { return o.frame(local.x, local.y) }
        let p = Self.turned(local.x, local.y, by: o.tilt)
        return (o.x + p.x, o.y + p.y)
    }

    /// The handle within `radius` pixels of a point of the picture, the tilt and skew handles first: each handle
    /// where the picture shows it, through the outline's `seen` under a camera.
    public static func hit(x: Double, y: Double, on o: SceneLayout.Outline, radius: Double, lift: Double) -> Handle? {
        ([.tilt, .skew] + allCases.filter(\.sizes)).first { h in
            let on = h.point(on: o, lift: lift), p = o.onPicture(x: on.x, y: on.y)
            return abs(p.x - x) <= radius && abs(p.y - y) <= radius
        }
    }

    /// The outline a sizing handle dragged to a point of the frame makes: the opposite edge or corner stays where
    /// it is. With `keepAspect` the outline keeps its proportions, as Shift does at a corner and as a thing whose
    /// size is one number always does. No side goes below a pixel. A box with an `affine` is sized along its own
    /// edges, in its own space, and keeps its matrix about the new center.
    public func resize(_ o: SceneLayout.Outline, to x: Double, _ y: Double, keepAspect: Bool) -> SceneLayout.Outline {
        let u = unit
        let p = o.affine != nil ? o.box(x, y) : Self.turned(x - o.x, y - o.y, by: -o.tilt)
        let anchor = (x: -u.x * o.w / 2, y: -u.y * o.h / 2)
        var w = o.w, h = o.h
        if u.x != 0 { w = max(1, (p.x - anchor.x) * u.x) }
        if u.y != 0 { h = max(1, (p.y - anchor.y) * u.y) }
        if keepAspect {
            let k = u.x != 0 && u.y != 0 ? max(w / o.w, h / o.h) : u.x != 0 ? w / o.w : h / o.h
            w = o.w * k
            h = o.h * k
        }
        let center = (x: u.x != 0 ? anchor.x + u.x * w / 2 : 0, y: u.y != 0 ? anchor.y + u.y * h / 2 : 0)
        if let affine = o.affine {
            let m = CGAffineTransform(translationX: center.x, y: center.y).concatenating(affine)
            var sized = SceneLayout.Outline(x: Double(m.tx), y: Double(m.ty), w: w, h: h, tilt: o.tilt, affine: m, pivot: o.pivot)
            (sized.seen, sized.moves) = (o.seen, o.moves)
            return sized
        }
        let c = Self.turned(center.x, center.y, by: o.tilt)
        var sized = SceneLayout.Outline(x: o.x + c.x, y: o.y + c.y, w: w, h: h, tilt: o.tilt)
        (sized.seen, sized.moves) = (o.seen, o.moves)
        return sized
    }

    /// The degrees the tilt handle dragged to a point turns the outline by: to a whole degree of the frame, or with
    /// `steps` to a multiple of 15, the shorter way round.
    public static func turn(_ o: SceneLayout.Outline, to x: Double, _ y: Double, steps: Bool) -> Double {
        guard x != o.x || y != o.y else { return 0 }
        // The handle points up the outline: at tilt θ its direction from the center is θ − 90° on screen.
        let raw = atan2(y - o.y, x - o.x) * 180 / .pi + 90
        let to = steps ? (raw / 15).rounded() * 15 : raw.rounded()
        var by = (to - o.tilt).truncatingRemainder(dividingBy: 360)
        if by >= 180 { by -= 360 }
        if by < -180 { by += 360 }
        return by
    }

    /// The skew along its width the skew handle dragged to a point sets, in whole degrees, or with `steps` a
    /// multiple of 15, between -89 and 89: the handle follows the pointer across, leaning the box's top over its
    /// bottom. Its height above the center, `h / 2 + lift`, is what the lean is measured against.
    public static func skew(_ o: SceneLayout.Outline, to x: Double, _ y: Double, lift: Double, steps: Bool) -> Double {
        // Across the box, in its own unturned axes: its skew is what moves the handle across.
        let p = turned(x - o.x, y - o.y, by: -o.tilt)
        let raw = atan((lift - p.x) / (o.h / 2 + lift)) * 180 / .pi
        let to = steps ? (raw / 15).rounded() * 15 : raw.rounded()
        return min(89, max(-89, to))
    }
}

public enum Placing {
    /// Why a gesture writes nothing, for the window's toasts.
    public struct Refusal: Error, Equatable, CustomStringConvertible {
        public let message: String
        public var description: String { message }
    }

    /// The edit a gesture on the selected things makes, or why it makes none. A move takes every one of them; a
    /// size or a turn is of one.
    public static func edit(_ gesture: Gesture, of addresses: [SceneFile.Address], in layout: SceneLayout, file: SceneFile) -> Result<Edit, Refusal> {
        var writes: [(SceneFile.Address, Any)] = []
        do {
            for a in addresses {
                guard let i = layout.index(of: a) else { throw Refusal(message: "`\(a)` is not in the movie") }
                writes += try self.writes(gesture, i, layout, file)
            }
            for (address, _) in writes { try free(address, file) }
        } catch let r as Refusal {
            return .failure(r)
        } catch {
            return .failure(Refusal(message: "\(error)"))
        }
        let edit = Edit(gesture.name, needs: addresses) { file in
            for (address, value) in writes {
                // No skew at all takes the key away, as the inspector's field does, unless a template gives one.
                if case .key("skew")? = address.steps.last, numbers(value)?.allSatisfy({ $0 == 0 }) == true {
                    if file.value(at: address) != nil { try file.remove(at: address) }
                    if numbers(current(address, file))?.allSatisfy({ $0 == 0 }) != false { continue }
                }
                try file.set(value, at: address)
            }
        }
        return .success(edit)
    }

    /// What a gesture does to each selected thing as it is drawn, as an affine in the frame's space: where the
    /// Stage sets the thing down at once, before the gesture's edit has been read. A move is the same shift for
    /// every one; a turn is about its box's center, as the edit turns it; a size takes its old box to its new one;
    /// a skew leans a box that has no matrix of its own about its center. Nil where a thing cannot be dragged
    /// (`refusal`), and for a skew of a box already placed by a matrix, which the edit's own preview shows.
    public static func affine(of gesture: Gesture, for addresses: [SceneFile.Address], in layout: SceneLayout) -> [SceneFile.Address: CGAffineTransform]? {
        // A box one unit a side, about its center, into the frame.
        func unit(_ o: SceneLayout.Outline) -> CGAffineTransform {
            let size = CGAffineTransform(scaleX: o.w, y: o.h)
            if let m = o.affine { return size.concatenating(m) }
            return size.concatenating(CGAffineTransform(rotationAngle: o.tilt * .pi / 180)).concatenating(CGAffineTransform(translationX: o.x, y: o.y))
        }
        func about(_ p: (x: Double, y: Double), _ m: CGAffineTransform) -> CGAffineTransform {
            CGAffineTransform(translationX: -p.x, y: -p.y).concatenating(m).concatenating(CGAffineTransform(translationX: p.x, y: p.y))
        }
        var out: [SceneFile.Address: CGAffineTransform] = [:]
        for address in addresses {
            guard refusal(address, in: layout) == nil, let i = layout.index(of: address), let outline = layout.items[i].outline else { return nil }
            switch gesture {
            case .move(let dx, let dy):
                out[address] = CGAffineTransform(translationX: dx, y: dy)
            case .turn(let by):
                out[address] = about(outline.frame(0, 0), CGAffineTransform(rotationAngle: by * .pi / 180))
            case .size(let new):
                guard outline.w != 0, outline.h != 0 else { return nil }
                out[address] = unit(outline).inverted().concatenating(unit(new))
            case .skew(let x):
                guard outline.affine == nil else { return nil }
                let turn = CGAffineTransform(rotationAngle: outline.tilt * .pi / 180)
                let lean = CGAffineTransform(a: 1, b: 0, c: tan(x * .pi / 180), d: 1, tx: 0, ty: 0)
                out[address] = about((outline.x, outline.y), turn.inverted().concatenating(lean).concatenating(turn))
            }
        }
        return out
    }

    /// An outline as it stands under `m`, an affine in the frame's space: where the Stage draws a thing's box and
    /// handles while it shows the thing moved. One that was only shifted and turned is still placed by its center
    /// and tilt.
    public static func moved(_ o: SceneLayout.Outline, by m: CGAffineTransform) -> SceneLayout.Outline {
        let box = o.affine ?? CGAffineTransform(rotationAngle: o.tilt * .pi / 180).concatenating(CGAffineTransform(translationX: o.x, y: o.y))
        let now = box.concatenating(m)
        var out = o
        out.x = Double(now.tx)
        out.y = Double(now.ty)
        out.tilt = atan2(Double(now.b), Double(now.a)) * 180 / .pi
        let plain = o.affine == nil && abs(now.a - now.d) < 1e-9 && abs(now.b + now.c) < 1e-9 && abs(hypot(now.a, now.b) - 1) < 1e-9
        out.affine = plain ? nil : now
        return out
    }

    /// Why the thing at `address` cannot be dragged now; nil when it can. A thing in motion here, or in a group that
    /// is, can be selected and not dragged: what holds its place is changing.
    public static func refusal(_ address: SceneFile.Address, in layout: SceneLayout) -> Refusal? {
        guard let i = layout.index(of: address) else { return Refusal(message: "`\(address)` is not in the movie") }
        if layout.items[i].locked { return Refusal(message: "`\(address)` is locked: unlock it in the Score to change it") }
        let item = layout.items[i]
        if item.copied {
            let ending = "a drag would move one copy, so change its values in the Property Inspector, where an edit changes every copy"
            if let copy = item.copy { return Refusal(message: "`\(address)` is drawn \(copy.count) times by its `each`: \(ending)") }
            // The nearest group above it that is a copy.
            var up = item.parent
            while let g = up {
                if let copy = layout.items[g].copy, let group = layout.items[g].address {
                    return Refusal(message: "`\(address)` is in `\(group)`, which its `each` draws \(copy.count) times: \(ending)")
                }
                up = layout.items[g].parent
            }
            return Refusal(message: "`\(address)` is drawn more than once by an `each`: \(ending)")
        }
        if !layout.isStill(i) {
            return Refusal(message: "`\(address)` is in motion at this time: it can be dragged where it stands still")
        }
        if layout.items[i].outline == nil { return Refusal(message: "`\(address)` is not in the frame at this time") }
        return nil
    }

    /// Whether sizing the thing at `address` keeps its proportions whatever the handle: a group, which is sized by a
    /// scale; a shape whose size is one number; one standing at the end of a move that scales it.
    public static func keepsAspect(_ address: SceneFile.Address, in layout: SceneLayout, file: SceneFile) -> Bool {
        guard let i = layout.index(of: address), let holders = layout.items[i].holders else { return false }
        if layout.items[i].origin != nil { return true }
        switch holders.size {
        case .rest:
            return number(current(address + "size", file)) != nil
        case .move(_, let m):
            guard let m else { return true }
            if let size = current(m + "size", file) as? [Any] { return size.count == 1 }
            return true
        case .state:
            return false
        }
    }

    // MARK: the writes

    static func writes(_ gesture: Gesture, _ i: Int, _ layout: SceneLayout, _ file: SceneFile) throws -> [(SceneFile.Address, Any)] {
        let item = layout.items[i]
        guard let address = item.address else { throw Refusal(message: "a cast member's own shapes are written in its file") }
        if let r = refusal(address, in: layout) { throw r }
        if let r = framedRefusal(gesture, item, address, file) { throw r }
        if current(address + "op", file) != nil {
            throw Refusal(message: "`\(address)` is built by `op` from the shapes in its `of`, and stands where they do: move them")
        }
        let outline = item.outline!, holders = item.holders!
        for h in [holders.place, holders.size, holders.tilt] { if let r = held(h, address) { throw r } }
        // The space its keys are written in: its group's, or the one a thing in no group is measured from, which
        // is the frame's for a scene and the cast member's own for a cast member drawn alone.
        let space: SceneLayout.Origin
        if let p = item.parent {
            guard let o = layout.items[p].origin else { throw Refusal(message: "`\(address)`'s group is not in the frame at this time") }
            space = o
        } else {
            space = layout.origin
        }
        func local(_ dx: Double, _ dy: Double) -> (x: Double, y: Double) {
            // An uneven or skewed group's space is taken back through its matrix's inverse.
            if let m = space.affine {
                let v = CGPoint(x: dx, y: dy).applying(CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d, tx: 0, ty: 0).inverted())
                return (Double(v.x), Double(v.y))
            }
            let v = Handle.turned(dx, dy, by: -space.tilt)
            return (v.x / space.scale, v.y / space.scale)
        }
        // A line is placed by its two ends, which a move carries; its length and direction are those ends too, so
        // the canvas neither resizes nor turns it.
        if let from = numbers(current(address + "from", file)) {
            switch gesture {
            case .move(let dx, let dy):
                if case .rest = holders.place {
                    let to = numbers(current(address + "to", file)) ?? from
                    let d = local(dx, dy)
                    return [pair(address + "from", from, d.x, d.y), pair(address + "to", to, d.x, d.y)]
                }
            case .size, .turn, .skew:
                throw Refusal(message: "`\(address)` is a line placed by `from` and `to`: change them in the Property Inspector")
            }
        }
        // What a frame pixel of the box's size is in its own space: an uneven group's outline is already its own.
        let unit = space.affine == nil ? space.scale : 1
        let pivotValue = current(address + "pivot", file)

        // What the gesture does in the frame: how far the point its place is written by moves (its center, or for
        // a group its origin, or for a shape with a pivot the pivot, which its `at` places), its new size there, and
        // its turn. `centered` is how far its box's center moves, which a `corner` is written by.
        let origin = item.origin
        var moved = (x: 0.0, y: 0.0)
        var centered = (x: 0.0, y: 0.0)
        var sized: SceneLayout.Outline?
        var turn = 0.0
        switch gesture {
        case .move(let dx, let dy):
            moved = (dx, dy)
            centered = moved
        case .size(let o):
            sized = o
            if let g = origin {
                let k = o.w / outline.w
                moved = (o.x - k * (outline.x - g.x) - g.x, o.y - k * (outline.y - g.y) - g.y)
            } else {
                centered = (o.x - outline.x, o.y - outline.y)
                moved = centered
                if outline.affine != nil {
                    // A named pivot is the same point of the new box; an offset one is the same pixels from its center.
                    let p = pivotValue is String ? Scene.pivotPoint(pivotValue, w: o.w, h: o.h) : outline.pivot
                    let now = o.frame(Double(p.x), Double(p.y)), was = outline.pivotInFrame
                    moved = (now.x - was.x, now.y - was.y)
                }
            }
        case .turn(let by):
            turn = by
            if let g = origin {
                let r = Handle.turned(g.x - outline.x, g.y - outline.y, by: by)
                moved = (outline.x + r.x - g.x, outline.y + r.y - g.y)
            } else if outline.pivot != .zero {
                // Turned about its box's center: the pivot, and so `at`, swings about it, in the group's own space.
                let was = outline.pivotInFrame
                var v = CGPoint(x: was.x - outline.x, y: was.y - outline.y)
                let spin = CGAffineTransform(rotationAngle: by * .pi / 180)
                if let m = space.affine {
                    let linear = CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d, tx: 0, ty: 0)
                    v = v.applying(linear.inverted().concatenating(spin).concatenating(linear))
                } else {
                    v = v.applying(spin)
                }
                moved = (outline.x + Double(v.x) - was.x, outline.y + Double(v.y) - was.y)
            }
        case .skew:
            // A skew leans the box about its pivot and moves nothing that places it.
            break
        }

        var out: [(SceneFile.Address, Any)] = []
        let d = local(moved.x, moved.y)
        let c = local(centered.x, centered.y)
        // The change of its size in its own space, which a `corner` is moved back by half of.
        let grown: (x: Double, y: Double) = sized.map { (($0.w - outline.w) / unit, ($0.h - outline.h) / unit) } ?? (0, 0)

        // The place.
        if d.x != 0 || d.y != 0 || c.x != 0 || c.y != 0 || grown.x != 0 || grown.y != 0 {
            switch holders.place {
            case .rest:
                let corner = origin == nil ? numbers(current(address + "corner", file)) : nil
                if let was = corner {
                    out.append(pair(address + "corner", was, c.x - grown.x / 2, c.y - grown.y / 2))
                } else {
                    out.append(pair(address + "at", numbers(current(address + "at", file)) ?? [0, 0], d.x, d.y))
                }
            case .move(_, let m):
                let m = try own(m, of: address, file)
                if current(m + "along", file) != nil {
                    throw Refusal(message: "`\(address)` stands at the end of a move along a path, which ends where the path does: move the path")
                }
                out.append(pair(m + "to", numbers(current(m + "to", file)) ?? [0, 0], d.x, d.y))
            case .state:
                throw held(holders.place, address)!
            }
        }

        // The size.
        if let o = sized {
            let k = o.w / outline.w
            let w = o.w / unit, h = o.h / unit
            switch (holders.size, origin) {
            case (.rest, nil):
                if number(current(address + "size", file)) != nil {
                    out.append((address + "size", whole(w)))
                } else {
                    out.append((address + "size", [whole(w), whole(h)]))
                }
            case (.rest, _):
                if let size = number(current(address + "size", file)) {
                    // A use drawn at a height: its height is what changes, and it sets the scale.
                    out.append((address + "size", whole(size * k)))
                } else if let fit = number(current(address + "fit", file)) {
                    out.append((address + "fit", whole(fit / k)))
                } else {
                    out.append((address + "scale", scaled(current(address + "scale", file), by: k)))
                }
            case (.move(_, let m), _):
                let m = try own(m, of: address, file)
                if origin == nil, let size = current(m + "size", file) as? [Any] {
                    out.append((m + "size", size.count == 1 ? [whole(w)] : [whole(w), whole(h)]))
                } else {
                    out.append((m + "scale", scaled(current(m + "scale", file), by: k)))
                }
            case (.state, _):
                throw held(holders.size, address)!
            }
        }

        // The tilt.
        if turn != 0 {
            switch holders.tilt {
            case .rest:
                out.append((address + "tilt", whole((number(current(address + "tilt", file)) ?? 0) + turn)))
            case .move(_, let m):
                let m = try own(m, of: address, file)
                out.append((m + "tilt", whole((number(current(m + "tilt", file)) ?? 0) + turn)))
            case .state:
                throw held(holders.tilt, address)!
            }
        }

        // The skew, written where the tilt is: on the thing at rest, or on the move it stands at the end of.
        if case .skew(let kx) = gesture {
            let target: SceneFile.Address
            switch holders.tilt {
            case .rest: target = address
            case .move(_, let m): target = try own(m, of: address, file)
            case .state: throw held(holders.tilt, address)!
            }
            let now = numbers(current(target + "skew", file)) ?? [0, 0]
            out.append((target + "skew", [whole(kx), whole(now.count > 1 ? now[1] : 0)]))
        }
        return out
    }

    /// The refusal for a gesture on a measure a `frame` formula decides without reading `pose`: whatever the drag
    /// wrote, the formula would put it back. A formula over `pose` moves with what the acts start from, so the
    /// resting key is written as for any other thing. Nil where the gesture's measure has no such formula.
    public static func framedRefusal(_ gesture: Gesture, _ item: SceneLayout.Item, _ address: SceneFile.Address, _ file: SceneFile) -> Refusal? {
        let (key, what): (String, String)
        switch gesture {
        case .move: (key, what) = ("at", "place")
        case .size: (key, what) = ("size", "size")
        case .turn: (key, what) = ("tilt", "tilt")
        case .skew: (key, what) = ("skew", "skew")
        }
        guard item.framed[key] == false else { return nil }
        let text = (current(address + "frame", file) as? [String: Any])?[key] as? String ?? "= …"
        let formula = text.hasPrefix("=") ? "frame.\(key) \(text)" : "frame.\(key) = \(text)"
        return Refusal(message: "`\(address)`'s \(what) is the formula `\(formula)`, which does not read `pose`: change it in the Property Inspector")
    }

    /// The refusal for a place, size or angle a state holds: a `go` made the move, and the state is written in the
    /// text; nil for a holder the canvas may write.
    public static func held(_ holder: SceneLayout.Holder, _ address: SceneFile.Address) -> Refusal? {
        guard case .state(let name, let go) = holder else { return nil }
        return Refusal(message: "`\(address)` stands where `\(go)` takes it, in the state `\(name)`: change `[state.\(name)]` in the text")
    }

    /// A move the thing's own table writes, which is the only kind the canvas changes: one its template gives is
    /// the template's.
    static func own(_ move: SceneFile.Address?, of address: SceneFile.Address, _ file: SceneFile) throws -> SceneFile.Address {
        guard let move, file.value(at: move) != nil else {
            throw Refusal(message: "`\(address)` stands at the end of a move its template gives: the Stage writes the shape, not the template")
        }
        return move
    }

    /// A pair of numbers moved by `dx`, `dy`, written whole.
    static func pair(_ address: SceneFile.Address, _ was: [Double], _ dx: Double, _ dy: Double) -> (SceneFile.Address, Any) {
        (address, [whole(was[0] + dx), whole(was[1] + dy)])
    }

    /// A `scale` of one number or two, every number multiplied by `k`: a resize keeps an uneven scale's proportions.
    static func scaled(_ was: Any?, by k: Double) -> Any {
        if let two = numbers(was) { return [hundredths(two[0] * k), hundredths(two[1] * k)] }
        return hundredths((number(was) ?? 1) * k)
    }

    /// The param a value names, where it is written with a `$` as a cast member's are: the name after the first `$` that
    /// a letter or `_` follows. Nil for a plain value.
    static func param(in any: Any?) -> String? {
        if let a = any as? [Any] { return a.lazy.compactMap { param(in: $0) }.first }
        guard let s = any as? String else { return nil }
        var i = s.startIndex
        while let at = s[i...].firstIndex(of: "$") {
            let name = s[s.index(after: at)...].prefix { $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }
            if let first = name.first, !first.isNumber { return String(name) }
            i = s.index(after: at)
        }
        return nil
    }

    /// Refuses a write to a key a param holds, saying which: the value is the param's, for every use to give, and
    /// a drag or a typed number would put a plain one in its place.
    static func free(_ address: SceneFile.Address, _ file: SceneFile) throws {
        if let formula = FieldValue.expression(current(address, file)) {
            throw Refusal(message: "`\(address)` is the formula `\(formula)`: change it in the Property Inspector, where it is edited as text")
        }
        guard let name = param(in: current(address, file)) else { return }
        throw Refusal(message: "`\(address)` is held by the param `$\(name)`: change the param, or release the field to a plain value.")
    }

    // MARK: reading

    /// The value a key has for the thing it is on: the file's, or for a shape that is `like` a template and does not
    /// say it, the template's.
    static func current(_ address: SceneFile.Address, _ file: SceneFile) -> Any? {
        if let v = file.value(at: address) { return v }
        // A shape of the scene's own list or of a shot's.
        guard let (list, i, rest) = ShapeList.under(address), !rest.isEmpty,
              let like = file.value(at: list.entry(i) + "like") as? String else { return nil }
        return file.value(at: SceneFile.Address([.key("template"), .key(like)] + rest))
    }

    static func number(_ any: Any?) -> Double? {
        if let i = any as? Int { return Double(i) }
        return any as? Double
    }

    static func numbers(_ any: Any?) -> [Double]? {
        guard let a = any as? [Any], a.count == 2, let x = number(a[0]), let y = number(a[1]) else { return nil }
        return [x, y]
    }

    static func whole(_ x: Double) -> Int { Int(x.rounded()) }

    /// A scale to two places, written as a whole number where it is one.
    static func hundredths(_ x: Double) -> Any {
        let r = (x * 100).rounded() / 100
        return r == r.rounded() ? Int(r) as Any : r as Any
    }
}

extension SceneFile.Address {
    /// The address of a key under this one: `shape[6]` + `"at"` is `shape[6].at`.
    static func + (a: SceneFile.Address, key: String) -> SceneFile.Address { SceneFile.Address(a.steps + [.key(key)]) }
}
