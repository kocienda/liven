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

    public var name: String {
        switch self {
        case .move: return "Move"
        case .size: return "Resize"
        case .turn: return "Rotate"
        }
    }
}

/// The handles about a selected thing's outline: eight to size it, and one off the top edge to turn it.
public enum Handle: CaseIterable, Equatable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left, tilt

    /// Where it sits on the unturned outline, from its centre, in halves of the width and the height.
    var unit: (x: Double, y: Double) {
        switch self {
        case .topLeft: return (-1, -1)
        case .top, .tilt: return (0, -1)
        case .topRight: return (1, -1)
        case .right: return (1, 0)
        case .bottomRight: return (1, 1)
        case .bottom: return (0, 1)
        case .bottomLeft: return (-1, 1)
        case .left: return (-1, 0)
        }
    }

    public var isCorner: Bool { unit.x != 0 && unit.y != 0 && self != .tilt }

    static func turned(_ x: Double, _ y: Double, by degrees: Double) -> (x: Double, y: Double) {
        let r = degrees * .pi / 180
        return (x * cos(r) - y * sin(r), x * sin(r) + y * cos(r))
    }

    /// Where the handle is in the frame; the tilt handle stands `lift` pixels above the top edge.
    public func point(on o: SceneLayout.Outline, lift: Double) -> (x: Double, y: Double) {
        let u = unit
        let local = (x: u.x * o.w / 2, y: u.y * o.h / 2 - (self == .tilt ? lift : 0))
        let p = Self.turned(local.x, local.y, by: o.tilt)
        return (o.x + p.x, o.y + p.y)
    }

    /// The handle within `radius` pixels of a point of the frame, the tilt handle first.
    public static func hit(x: Double, y: Double, on o: SceneLayout.Outline, radius: Double, lift: Double) -> Handle? {
        ([.tilt] + allCases.filter { $0 != .tilt }).first { h in
            let p = h.point(on: o, lift: lift)
            return abs(p.x - x) <= radius && abs(p.y - y) <= radius
        }
    }

    /// The outline a sizing handle dragged to a point of the frame makes: the opposite edge or corner stays where
    /// it is. With `keepAspect` the outline keeps its proportions, as Shift does at a corner and as a thing whose
    /// size is one number always does. No side goes below a pixel.
    public func resize(_ o: SceneLayout.Outline, to x: Double, _ y: Double, keepAspect: Bool) -> SceneLayout.Outline {
        let u = unit
        let p = Self.turned(x - o.x, y - o.y, by: -o.tilt)
        let anchor = (x: -u.x * o.w / 2, y: -u.y * o.h / 2)
        var w = o.w, h = o.h
        if u.x != 0 { w = max(1, (p.x - anchor.x) * u.x) }
        if u.y != 0 { h = max(1, (p.y - anchor.y) * u.y) }
        if keepAspect {
            let k = u.x != 0 && u.y != 0 ? max(w / o.w, h / o.h) : u.x != 0 ? w / o.w : h / o.h
            w = o.w * k
            h = o.h * k
        }
        let centre = (x: u.x != 0 ? anchor.x + u.x * w / 2 : 0, y: u.y != 0 ? anchor.y + u.y * h / 2 : 0)
        let c = Self.turned(centre.x, centre.y, by: o.tilt)
        return SceneLayout.Outline(x: o.x + c.x, y: o.y + c.y, w: w, h: h, tilt: o.tilt)
    }

    /// The degrees the tilt handle dragged to a point turns the outline by: to a whole degree of the frame, or with
    /// `steps` to a multiple of 15, the shorter way round.
    public static func turn(_ o: SceneLayout.Outline, to x: Double, _ y: Double, steps: Bool) -> Double {
        guard x != o.x || y != o.y else { return 0 }
        // The handle points up the outline: at tilt θ its direction from the centre is θ − 90° on screen.
        let raw = atan2(y - o.y, x - o.x) * 180 / .pi + 90
        let to = steps ? (raw / 15).rounded() * 15 : raw.rounded()
        var by = (to - o.tilt).truncatingRemainder(dividingBy: 360)
        if by >= 180 { by -= 360 }
        if by < -180 { by += 360 }
        return by
    }
}

public enum Placing {
    /// Why a gesture writes nothing, for the window's bar.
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
                guard let i = layout.index(of: a) else { throw Refusal(message: "`\(a)` is not in the scene") }
                writes += try self.writes(gesture, i, layout, file)
            }
            for (address, _) in writes { try free(address, file) }
        } catch let r as Refusal {
            return .failure(r)
        } catch {
            return .failure(Refusal(message: "\(error)"))
        }
        let edit = Edit(gesture.name, needs: addresses) { file in
            for (address, value) in writes { try file.set(value, at: address) }
        }
        return .success(edit)
    }

    /// Why the thing at `address` cannot be dragged now; nil when it can. A thing in motion here, or in a group that
    /// is, can be selected and not dragged: what holds its place is changing.
    public static func refusal(_ address: SceneFile.Address, in layout: SceneLayout) -> Refusal? {
        guard let i = layout.index(of: address) else { return Refusal(message: "`\(address)` is not in the scene") }
        if layout.items[i].locked { return Refusal(message: "`\(address)` is locked: unlock it on the timeline to change it") }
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
        }
    }

    // MARK: the writes

    static func writes(_ gesture: Gesture, _ i: Int, _ layout: SceneLayout, _ file: SceneFile) throws -> [(SceneFile.Address, Any)] {
        let item = layout.items[i]
        guard let address = item.address else { throw Refusal(message: "a prop's own shapes are written in the prop's file") }
        if let r = refusal(address, in: layout) { throw r }
        if current(address + "op", file) != nil {
            throw Refusal(message: "`\(address)` is built by `op` from the shapes in its `of`, and stands where they do: move them")
        }
        let outline = item.outline!, holders = item.holders!
        // The space its keys are written in: its group's, or the one a thing in no group is measured from, which
        // is the frame's for a scene and the prop's own for a prop drawn alone.
        let space: SceneLayout.Origin
        if let p = item.parent {
            guard let o = layout.items[p].origin else { throw Refusal(message: "`\(address)`'s group is not in the frame at this time") }
            space = o
        } else {
            space = layout.origin
        }
        func local(_ dx: Double, _ dy: Double) -> (x: Double, y: Double) {
            let v = Handle.turned(dx, dy, by: -space.tilt)
            return (v.x / space.scale, v.y / space.scale)
        }

        // What the gesture does in the frame: how far the point its place is written by moves (its centre, or for
        // a group its origin), its new size there, and its turn.
        let origin = item.origin
        var moved = (x: 0.0, y: 0.0)
        var sized: SceneLayout.Outline?
        var turn = 0.0
        switch gesture {
        case .move(let dx, let dy):
            moved = (dx, dy)
        case .size(let o):
            sized = o
            if let g = origin {
                let k = o.w / outline.w
                moved = (o.x - k * (outline.x - g.x) - g.x, o.y - k * (outline.y - g.y) - g.y)
            } else {
                moved = (o.x - outline.x, o.y - outline.y)
            }
        case .turn(let by):
            turn = by
            if let g = origin {
                let r = Handle.turned(g.x - outline.x, g.y - outline.y, by: by)
                moved = (outline.x + r.x - g.x, outline.y + r.y - g.y)
            }
        }

        var out: [(SceneFile.Address, Any)] = []
        let d = local(moved.x, moved.y)
        // The change of its size in its own space, which a `corner` is moved back by half of.
        let grown: (x: Double, y: Double) = sized.map { (($0.w - outline.w) / space.scale, ($0.h - outline.h) / space.scale) } ?? (0, 0)

        // The place.
        if d.x != 0 || d.y != 0 || grown.x != 0 || grown.y != 0 {
            switch holders.place {
            case .rest:
                let corner = origin == nil ? numbers(current(address + "corner", file)) : nil
                if let c = corner {
                    out.append(pair(address + "corner", c, d.x - grown.x / 2, d.y - grown.y / 2))
                } else {
                    out.append(pair(address + "at", numbers(current(address + "at", file)) ?? [0, 0], d.x, d.y))
                }
            case .move(_, let m):
                let m = try own(m, of: address, file)
                if current(m + "along", file) != nil {
                    throw Refusal(message: "`\(address)` stands at the end of a move along a path, which ends where the path does: move the path")
                }
                out.append(pair(m + "to", numbers(current(m + "to", file)) ?? [0, 0], d.x, d.y))
            }
        }

        // The size.
        if let o = sized {
            let k = o.w / outline.w
            let w = o.w / space.scale, h = o.h / space.scale
            switch (holders.size, origin) {
            case (.rest, nil):
                if number(current(address + "size", file)) != nil {
                    out.append((address + "size", whole(w)))
                } else {
                    out.append((address + "size", [whole(w), whole(h)]))
                }
            case (.rest, _):
                if let fit = number(current(address + "fit", file)) {
                    out.append((address + "fit", whole(fit / k)))
                } else {
                    out.append((address + "scale", hundredths((number(current(address + "scale", file)) ?? 1) * k)))
                }
            case (.move(_, let m), _):
                let m = try own(m, of: address, file)
                if origin == nil, let size = current(m + "size", file) as? [Any] {
                    out.append((m + "size", size.count == 1 ? [whole(w)] : [whole(w), whole(h)]))
                } else {
                    out.append((m + "scale", hundredths((number(current(m + "scale", file)) ?? 1) * k)))
                }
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
            }
        }
        return out
    }

    /// A move the thing's own table writes, which is the only kind the canvas changes: one its template gives is
    /// the template's.
    static func own(_ move: SceneFile.Address?, of address: SceneFile.Address, _ file: SceneFile) throws -> SceneFile.Address {
        guard let move, file.value(at: move) != nil else {
            throw Refusal(message: "`\(address)` stands at the end of a move its template gives: the canvas writes the shape, not the template")
        }
        return move
    }

    /// A pair of numbers moved by `dx`, `dy`, written whole.
    static func pair(_ address: SceneFile.Address, _ was: [Double], _ dx: Double, _ dy: Double) -> (SceneFile.Address, Any) {
        (address, [whole(was[0] + dx), whole(was[1] + dy)])
    }

    /// The param a value names, where it is written with a `$` as a prop's are: the name after the first `$` that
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
        guard let name = param(in: current(address, file)) else { return }
        throw Refusal(message: "`\(address)` is held by the param `$\(name)`: change the param, or release the field to a plain value.")
    }

    // MARK: reading

    /// The value a key has for the thing it is on: the file's, or for a shape that is `like` a template and does not
    /// say it, the template's.
    static func current(_ address: SceneFile.Address, _ file: SceneFile) -> Any? {
        if let v = file.value(at: address) { return v }
        let s = address.steps
        guard s.count > 2, s[0] == .key("shape"), case .index = s[1],
              let like = file.value(at: SceneFile.Address(Array(s[0...1]) + [.key("like")])) as? String else { return nil }
        return file.value(at: SceneFile.Address([.key("template"), .key(like)] + s[2...]))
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
