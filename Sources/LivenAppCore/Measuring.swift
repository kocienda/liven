// What the inspector's Arrange panes show and write. Where `Placing` writes a drag as a change in the frame, a typed
// number is set whole in the key that holds the thing now, in that key's own terms: X and Y are `at`, or `corner`, or
// the `to` of the move the thing stands at the end of; a child's are in its group's space, and a thing `on` a part
// has its offset from the part. Size is `size` in the form the file has (one number or two), a group's `scale` or
// `fit`, or the move's `size` or `scale`. Angle is `tilt`, the thing's or the move's. Which key holds what is the
// layout's `holders` at the playhead. A value a template gives is read from the template and written on the shape.

import Foundation
import LivenKit

public enum Measuring {
    /// A thing's size, as the key that holds it says it.
    public enum Size: Equatable {
        /// A width and a height.
        case pair(width: Double, height: Double)
        /// One number, the width; the height follows from the shape and is shown, not typed.
        case one(width: Double, height: Double)
        /// A scale: a group's, or a move's.
        case scale(Double)
        /// The width a group's children were written for, of the part the group is placed on.
        case fit(Double)
        /// A cast member use's height, which sets the scale it is drawn at.
        case height(Double)
    }

    /// What the three panes show for one thing.
    public struct Reading: Equatable {
        public var x: Double, y: Double
        public var size: Size
        public var angle: Double
        /// The key each is held by where it is not the resting one ("corner", "move 2 · to"); nil for `at`, `size`,
        /// `scale`, `fit` and `tilt`.
        public var placeKey: String?, sizeKey: String?, angleKey: String?

        public init(x: Double, y: Double, size: Size, angle: Double, placeKey: String? = nil, sizeKey: String? = nil, angleKey: String? = nil) {
            self.x = x; self.y = y; self.size = size; self.angle = angle
            self.placeKey = placeKey; self.sizeKey = sizeKey; self.angleKey = angleKey
        }
    }

    /// One number of the panes.
    public enum Measure: Equatable {
        case x, y, width, height, scale, fit, size, angle

        /// The edit's name, which is the gesture's on the canvas.
        public var name: String {
            switch self {
            case .x, .y: return "Move"
            case .width, .height, .scale, .fit, .size: return "Resize"
            case .angle: return "Rotate"
            }
        }
    }

    /// Why the panes write nothing now, as one line; nil when they do.
    public static func held(_ address: SceneFile.Address, in layout: SceneLayout) -> String? {
        guard let i = layout.index(of: address) else { return "It is not in the movie." }
        if layout.items[i].holders == nil { return "In motion at this time. Move the playhead to where it stands still." }
        if !layout.isStill(i) { return "Its group is in motion at this time. Move the playhead to where it stands still." }
        if let h = layout.items[i].holders, let r = [h.place, h.size, h.tilt].lazy.compactMap({ Placing.held($0, address) }).first { return r.message }
        return nil
    }

    /// The gesture on the Stage a typed place, width, height or angle equals, where it equals one: a move by how
    /// far the number went, in the frame; a size of a box placed by its center, about that center; a turn of a
    /// shape about its center. Nil for any other number, and wherever the thing's space, pivot or corner makes
    /// the typed number something a gesture is not.
    public static func gesture(_ measure: Measure, to value: Double, of address: SceneFile.Address, in layout: SceneLayout, file: SceneFile) -> Gesture? {
        guard let i = layout.index(of: address), let outline = layout.items[i].outline, let now = reading(of: address, in: layout, file: file) else { return nil }
        let item = layout.items[i]
        let space: SceneLayout.Origin
        if let p = item.parent {
            guard let o = layout.items[p].origin else { return nil }
            space = o
        } else {
            space = layout.origin
        }
        guard space.affine == nil else { return nil }
        switch measure {
        case .x, .y:
            let d = (value - (measure == .x ? now.x : now.y)) * space.scale
            let v = Handle.turned(measure == .x ? d : 0, measure == .y ? d : 0, by: space.tilt)
            return .move(dx: v.x, dy: v.y)
        case .angle:
            guard item.origin == nil, outline.pivot == .zero, outline.affine == nil else { return nil }
            return .turn(by: value - now.angle)
        case .width, .height:
            guard item.origin == nil, outline.affine == nil, outline.pivot == .zero, now.placeKey != "corner", case .pair(let w, let h) = now.size, w != 0, h != 0 else { return nil }
            var o = outline
            if measure == .width { o.w = outline.w * value / w } else { o.h = outline.h * value / h }
            return .size(o)
        case .scale, .fit, .size:
            return nil
        }
    }

    /// What the file says of the thing's place, size and tilt in the keys that hold them at the layout's time; nil
    /// while it is in motion or not in the scene.
    public static func reading(of address: SceneFile.Address, in layout: SceneLayout, file: SceneFile) -> Reading? {
        guard let i = layout.index(of: address), layout.isStill(i), let holders = layout.items[i].holders else { return nil }
        // A state holds it: its numbers are the state's, written in the text.
        if [holders.place, holders.size, holders.tilt].contains(where: { Placing.held($0, address) != nil }) { return nil }
        // A line is placed by its two ends, which its own fields show.
        if Placing.current(address + "from", file) != nil { return nil }
        let item = layout.items[i]
        let group = item.origin != nil || isGroup(item)
        func pair(_ a: SceneFile.Address) -> [Double] { Placing.numbers(Placing.current(a, file)) ?? [0, 0] }
        func number(_ a: SceneFile.Address, or d: Double) -> Double { Placing.number(Placing.current(a, file)) ?? d }

        var r = Reading(x: 0, y: 0, size: .scale(1), angle: 0)
        switch holders.place {
        case .rest:
            if !group, let c = Placing.numbers(Placing.current(address + "corner", file)) {
                (r.x, r.y, r.placeKey) = (c[0], c[1], "corner")
            } else {
                let at = pair(address + "at")
                (r.x, r.y) = (at[0], at[1])
            }
        case .move(let k, let m):
            let to = m.map { pair($0 + "to") } ?? [0, 0]
            (r.x, r.y, r.placeKey) = (to[0], to[1], label(k, address, file) + " · to")
        case .state:
            return nil
        }

        // A size of one number has the height the shape gives it, which the outline has, through its groups.
        func one(_ w: Double) -> Size {
            let aspect = item.outline.map { $0.w > 0 ? $0.h / $0.w : 1 } ?? 1
            return .one(width: w, height: (w * aspect * 100).rounded() / 100)
        }
        switch holders.size {
        case .rest:
            if group {
                if let size = Placing.number(Placing.current(address + "size", file)) {
                    r.size = .height(size)
                } else if let fit = Placing.number(Placing.current(address + "fit", file)) {
                    r.size = .fit(fit)
                } else {
                    r.size = .scale(number(address + "scale", or: 1))
                }
            } else if let w = Placing.number(Placing.current(address + "size", file)) {
                r.size = one(w)
            } else {
                let size = pair(address + "size")
                r.size = .pair(width: size[0], height: size[1])
            }
        case .move(let k, let m):
            let name = label(k, address, file)
            if !group, let m, let size = Placing.current(m + "size", file) as? [Any], let w = size.first.flatMap(Placing.number) {
                r.size = size.count == 1 ? one(w) : .pair(width: w, height: size.count > 1 ? Placing.number(size[1]) ?? w : w)
                r.sizeKey = name + " · size"
            } else {
                r.size = .scale(m.map { number($0 + "scale", or: 1) } ?? 1)
                r.sizeKey = name + " · scale"
            }
        case .state:
            return nil
        }

        switch holders.tilt {
        case .rest:
            r.angle = number(address + "tilt", or: 0)
        case .move(let k, let m):
            r.angle = m.map { number($0 + "tilt", or: 0) } ?? 0
            r.angleKey = label(k, address, file) + " · tilt"
        case .state:
            return nil
        }
        return r
    }

    /// One number typed: set whole in the key that holds it at the layout's time, the other number of a pair kept as
    /// the file has it. A place, a size and an angle are written whole, a scale to hundredths. The edit is refused
    /// while the thing is in motion, and for a move its template gives.
    public static func set(_ measure: Measure, to value: Double, of address: SceneFile.Address, in layout: SceneLayout) -> Edit {
        Edit(measure.name, needs: [address]) { file in
            if let why = held(address, in: layout) { throw Placing.Refusal(message: why) }
            guard let i = layout.index(of: address), let holders = layout.items[i].holders,
                  let now = reading(of: address, in: layout, file: file) else { return }
            let group = layout.items[i].origin != nil || isGroup(layout.items[i])
            func key(_ holder: SceneLayout.Holder, rest: String, move: String) throws -> SceneFile.Address {
                switch holder {
                case .rest: return address + rest
                case .move(_, let m): return try Placing.own(m, of: address, file) + move
                case .state: throw Placing.held(holder, address)!
                }
            }
            switch measure {
            case .x, .y:
                let at = try key(holders.place, rest: now.placeKey == "corner" ? "corner" : "at", move: "to")
                try Placing.free(at, file)
                try file.set([Placing.whole(measure == .x ? value : now.x), Placing.whole(measure == .y ? value : now.y)], at: at)
            case .width, .height:
                let at = try key(holders.size, rest: "size", move: "size")
                try Placing.free(at, file)
                let rest = holders.size == .rest
                switch now.size {
                case .pair(let w, let h):
                    try file.set([Placing.whole(measure == .width ? value : w), Placing.whole(measure == .height ? value : h)], at: at)
                case .one:
                    // The height is the shape's to say; a width is written in the form the file has.
                    guard measure == .width else { return }
                    try file.set(rest ? Placing.whole(value) as Any : [Placing.whole(value)] as Any, at: at)
                case .scale, .fit, .height:
                    return
                }
            case .scale:
                guard case .scale = now.size else { return }
                let at = try key(holders.size, rest: "scale", move: "scale")
                try Placing.free(at, file)
                try file.set(Placing.hundredths(value), at: at)
            case .fit:
                guard group, case .fit = now.size else { return }
                try file.set(Placing.whole(value), at: address + "fit")
            case .size:
                guard group, case .height = now.size else { return }
                try Placing.free(address + "size", file)
                try file.set(Placing.whole(value), at: address + "size")
            case .angle:
                let at = try key(holders.tilt, rest: "tilt", move: "tilt")
                try Placing.free(at, file)
                try file.set(Placing.whole(value), at: at)
            }
        }
    }

    /// Where a measure is written as a formula: the formula's text, the key that holds the measure now (as `set`
    /// writes it), and for a list whose element alone is a formula, that element (0 for X or a width, 1 for Y or
    /// a height). A whole-point formula (`at = "= …"`) is shown in both X and Y and written whole from either.
    /// Nil where the measure is a plain number, or is not held here.
    public static func expression(_ measure: Measure, of address: SceneFile.Address, in layout: SceneLayout, file: SceneFile) -> (text: String, key: SceneFile.Address, element: Int?)? {
        guard let (at, element) = holder(measure, of: address, in: layout, file: file) else { return nil }
        let value = Placing.current(at, file)
        if let list = value as? [Any] {
            guard let element, list.indices.contains(element), let text = FieldValue.expression(list[element]) else { return nil }
            return (text, at, element)
        }
        guard let text = FieldValue.expression(value) else { return nil }
        return (text, at, nil)
    }

    /// The key that holds a measure now, as `set` writes it, and the element of its list that is the measure (0
    /// for X or a width, 1 for Y or a height; nil for one number). Nil where the measure is not held here.
    public static func holder(_ measure: Measure, of address: SceneFile.Address, in layout: SceneLayout, file: SceneFile) -> (key: SceneFile.Address, element: Int?)? {
        guard let i = layout.index(of: address), let holders = layout.items[i].holders,
              let now = reading(of: address, in: layout, file: file) else { return nil }
        func key(_ holder: SceneLayout.Holder, rest: String, move: String) -> SceneFile.Address? {
            switch holder {
            case .rest: return address + rest
            case .move(_, let m): return (try? Placing.own(m, of: address, file)).map { $0 + move }
            // A state holds it: no key of the thing's own is written there.
            case .state: return nil
            }
        }
        let at: SceneFile.Address?, element: Int?
        switch measure {
        case .x, .y:
            at = key(holders.place, rest: now.placeKey == "corner" ? "corner" : "at", move: "to")
            element = measure == .x ? 0 : 1
        case .width, .height:
            at = key(holders.size, rest: "size", move: "size")
            element = measure == .width ? 0 : 1
        case .scale:
            at = key(holders.size, rest: "scale", move: "scale")
            element = nil
        case .fit:
            at = address + "fit"
            element = nil
        case .size:
            at = address + "size"
            element = nil
        case .angle:
            at = key(holders.tilt, rest: "tilt", move: "tilt")
            element = nil
        }
        guard let at else { return nil }
        return (at, element)
    }

    /// Whether a shape draws its shadow: on unless the file, or its template, says otherwise.
    public static func shadow(of shape: SceneFile.Address, in file: SceneFile) -> Bool {
        (Placing.current(shape + "shadow", file) as? Bool) ?? true
    }

    /// The shadow switched: `shadow = false` written on the shape, and taken away again where that leaves it on;
    /// where a template turns it off, on is written.
    public static func setShadow(_ on: Bool, of shape: SceneFile.Address) -> Edit {
        Edit("Shadow", needs: [shape]) { file in
            let at = shape + "shadow"
            if file.value(at: at) != nil { try file.remove(at: at) }
            if shadow(of: shape, in: file) != on { try file.set(on, at: at) }
        }
    }

    /// A shape's or a group's opacity at rest: what the file, or its template, says; 1 where neither does.
    public static func opacity(of thing: SceneFile.Address, in file: SceneFile) -> Double {
        Placing.number(Placing.current(thing + "opacity", file)) ?? 1
    }

    /// The opacity set, from 0 to 1 to two places: written on the thing, and taken away where that leaves it at what
    /// it would be without it.
    public static func setOpacity(_ value: Double, of thing: SceneFile.Address) -> Edit {
        Edit("Opacity", needs: [thing]) { file in
            let at = thing + "opacity"
            let held = Placing.hundredths(min(1, max(0, value)))
            if file.value(at: at) != nil { try file.remove(at: at) }
            if opacity(of: thing, in: file) != Placing.number(held) { try file.set(held, at: at) }
        }
    }

    /// A shape's or a group's skew at rest, `[x, y]` in degrees: what the file, or its template, says; `[0, 0]` where
    /// neither does.
    public static func skew(of thing: SceneFile.Address, in file: SceneFile) -> [Double] {
        Placing.numbers(Placing.current(thing + "skew", file)) ?? [0, 0]
    }

    /// The skew set, each number a whole degree between -89 and 89; no skew at all takes the key away.
    public static func setSkew(_ value: [Double], of thing: SceneFile.Address) -> Edit {
        Edit("Skew", needs: [thing]) { file in
            let at = thing + "skew"
            let held = value.map { Placing.whole(min(89, max(-89, $0))) }
            if file.value(at: at) != nil { try file.remove(at: at) }
            if skew(of: thing, in: file).map(Placing.whole) != held { try file.set(held, at: at) }
        }
    }

    /// A shape's pivot as the file names it, its own or its template's: one of the nine names, or nil for none or
    /// for one written as an offset.
    public static func pivot(of shape: SceneFile.Address, in file: SceneFile) -> String? {
        (Placing.current(shape + "pivot", file) as? String).flatMap { $0 == "center" ? nil : $0 }
    }

    /// The pivot set, nil for none, with the `at` that keeps the box where it stands, as one edit: `at` places the
    /// pivot, so a new pivot is a new place for the same box. `rest` is where the shape stands at rest
    /// (`Scene.rest(at:)`); a shape placed by `corner` keeps its box by its `corner` alone.
    public static func setPivot(_ name: String?, of shape: SceneFile.Address, rest: SceneLayout.Outline) -> Edit {
        Edit("Pivot", needs: [shape]) { file in
            let key = shape + "pivot"
            let was = rest.pivotInFrame
            let point = Scene.pivotPoint(name, w: rest.w, h: rest.h)
            let now = rest.frame(Double(point.x), Double(point.y))
            if file.value(at: key) != nil { try file.remove(at: key) }
            if let name, name != "center", pivot(of: shape, in: file) != name { try file.set(name, at: key) }
            guard Placing.current(shape + "corner", file) == nil, let at = Placing.numbers(Placing.current(shape + "at", file)) else { return }
            let moved = [Placing.whole(at[0] + now.x - was.x), Placing.whole(at[1] + now.y - was.y)]
            if moved.map(Double.init) != at { try file.set(moved, at: shape + "at") }
        }
    }

    /// The group a thing is `in` and the part it is placed `on`, as the file says them, its own or its template's.
    public static func placed(_ address: SceneFile.Address, in file: SceneFile) -> (in: String?, on: String?) {
        (Placing.current(address + "in", file) as? String, Placing.current(address + "on", file) as? String)
    }

    static func isGroup(_ item: SceneLayout.Item) -> Bool {
        if case .shape = item.kind { return false }
        return true
    }

    /// A move as a caption names it: "move" where the thing has one, "move 2" where it has several.
    static func label(_ index: Int, _ address: SceneFile.Address, _ file: SceneFile) -> String {
        let several = (Placing.current(address + "move", file) as? [Any]).map { $0.count > 1 } ?? false
        return several ? "move \(index + 1)" : "move"
    }
}
