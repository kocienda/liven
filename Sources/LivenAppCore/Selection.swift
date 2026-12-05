// What is selected on the canvas, as Keynote selects: a click takes the topmost thing under it, and for a shape in a
// group the outermost group; a double-click goes one level in; Shift-click adds and takes away; a drag on empty canvas
// takes what the rectangle touches; Escape steps out a level and then clears. A cast member's use is one thing and cannot be
// entered, since its shapes are the cast member file's. The selection is a set of addresses in the scene file, so it outlives
// a reload, and is resolved again against each new layout. A hidden thing is not drawn and so not chosen; a locked one
// is not chosen either, a click going through it to what is under it, though a thing selected before it was locked
// stays selected, and `Placing` refuses to move it. In a movie with shots the engine puts each shot's things in a group of
// the shot's own, which the file writes no group for: that group is no level here, never selected and never gone
// into, so a shot's things are chosen as a scene's own are.

import CoreGraphics
import LivenKit

public struct Selection: Equatable {
    /// The things selected, in the order they were selected.
    public private(set) var addresses: [SceneFile.Address] = []
    /// The group a double-click has gone into: clicks choose among its children. Nil at the top level.
    public private(set) var scope: SceneFile.Address?

    public init(_ addresses: [SceneFile.Address] = [], scope: SceneFile.Address? = nil) {
        self.addresses = addresses
        self.scope = scope
    }

    public var isEmpty: Bool { addresses.isEmpty }

    /// The selected things' places in `layout`, in order.
    public func indices(in layout: SceneLayout) -> [Int] { addresses.flatMap { layout.indices(of: $0) } }

    // MARK: the gestures

    /// A click at a point of the frame. Without Shift it selects what is under it (nothing on empty canvas, which
    /// also leaves any group gone into); with Shift it adds that thing, or takes it away if it was selected.
    public mutating func click(x: Double, y: Double, shift: Bool, in layout: SceneLayout) {
        guard let (target, level) = Self.target(x: x, y: y, scope: scope, in: layout), let address = layout.items[target].address else {
            if !shift { self = Selection() }
            return
        }
        choose(address, at: level, shift: shift)
    }

    /// A thing chosen by its address at `level`, the group it is in, as a click on the canvas or on a row of the
    /// timeline chooses it: without Shift it alone is selected; with Shift it is added, or taken away if it was
    /// selected, and a thing at another level than the selection's starts the selection again.
    public mutating func choose(_ address: SceneFile.Address, at level: SceneFile.Address?, shift: Bool) {
        if shift {
            if level != scope { addresses = [] }
            if let i = addresses.firstIndex(of: address) { addresses.remove(at: i) } else { addresses.append(address) }
        } else {
            addresses = [address]
        }
        scope = level.flatMap { ShapeList.isShot($0) ? nil : $0 }
    }

    /// A double-click: into the group the click would select, choosing the child under the point; on a shape or a
    /// cast member's use, the same as a click.
    public mutating func doubleClick(x: Double, y: Double, in layout: SceneLayout) {
        guard let (target, level) = Self.target(x: x, y: y, scope: scope, in: layout) else {
            self = Selection()
            return
        }
        if case .group = layout.items[target].kind, let group = layout.items[target].address,
           let (inner, _) = Self.target(x: x, y: y, scope: group, in: layout), let address = layout.items[inner].address {
            addresses = [address]
            scope = group
        } else if let address = layout.items[target].address {
            addresses = [address]
            scope = level
        }
    }

    /// Escape: out of the group gone into, selecting it; at the top level, nothing.
    public mutating func escape(in layout: SceneLayout) {
        guard let group = scope else {
            self = Selection()
            return
        }
        addresses = [group]
        scope = layout.index(of: group).flatMap { layout.items[$0].parent }.flatMap { layout.items[$0].address }
            .flatMap { ShapeList.isShot($0) ? nil : $0 }
    }

    /// A rectangle dragged on empty canvas, in frame pixels: the things at this level that it touches, drawn now.
    /// With Shift they are added to what is selected.
    public mutating func select(in rect: CGRect, shift: Bool, in layout: SceneLayout) {
        let touched = Self.candidates(scope: scope, in: layout).filter { i in
            guard layout.items[i].drawn, !layout.items[i].locked, let o = layout.items[i].outline else { return false }
            return Self.bounds(o).intersects(rect)
        }.compactMap { layout.items[$0].address }
        if shift {
            for a in touched where !addresses.contains(a) { addresses.append(a) }
        } else {
            addresses = touched
        }
    }

    /// Select All: every thing at this level that is drawn now and not locked, as a rectangle over the whole frame
    /// would take, in draw order and each written thing once however many copies its `each` makes.
    public mutating func selectAll(in layout: SceneLayout) {
        var all: [SceneFile.Address] = []
        for i in Self.candidates(scope: scope, in: layout) {
            let item = layout.items[i]
            guard item.drawn, !item.locked, let a = item.address, !all.contains(a) else { continue }
            all.append(a)
        }
        addresses = all
    }

    /// The selection against a new layout: what is no longer there is dropped, and a group gone into that is gone
    /// leaves the selection at the top level.
    public mutating func resolve(in layout: SceneLayout) {
        addresses = addresses.filter { layout.index(of: $0) != nil }
        if let s = scope, layout.index(of: s) == nil { scope = nil }
    }

    // MARK: the rules

    /// The topmost drawn shape under a point: the last one drawn whose outline holds the point, in the frame's own
    /// order where a `frame.z` gives one (`SceneLayout.drawOrder`), else in the layout's, where shapes come after
    /// groups and are drawn in order.
    public static func topmost(x: Double, y: Double, in layout: SceneLayout) -> Int? {
        func hit(_ i: Int) -> Bool {
            let item = layout.items[i]
            guard case .shape = item.kind, item.drawn, !item.locked, let o = item.outline else { return false }
            return o.contains(x: x, y: y)
        }
        if let order = layout.drawOrder { return order.reversed().first(where: hit) }
        return layout.items.indices.reversed().first(where: hit)
    }

    /// What a click at a point selects with `scope` gone into, and the level it is at: from the shape under the point
    /// (or the cast member's use it belongs to) up through its groups, the one just inside `scope`; when `scope` is not
    /// among them, the outermost, at the top level.
    public static func target(x: Double, y: Double, scope: SceneFile.Address?, in layout: SceneLayout) -> (Int, SceneFile.Address?)? {
        guard let hit = topmost(x: x, y: y, in: layout) else { return nil }
        var chain = [layout.items[hit].use ?? hit]
        while let up = layout.items[chain.last!].parent { chain.append(up) }
        // A shot's own group is no level: the chain ends below it.
        if chain.count > 1, isShot(chain.last!, in: layout) { chain.removeLast() }
        if let scope, let at = chain.firstIndex(where: { layout.items[$0].address == scope }), at > 0 {
            return (chain[at - 1], scope)
        }
        return (chain.last!, nil)
    }

    /// The things a rectangle chooses among: the children of `scope`, or everything in no group, a shot's own group
    /// counting as none.
    static func candidates(scope: SceneFile.Address?, in layout: SceneLayout) -> [Int] {
        let parent = scope.flatMap { layout.index(of: $0) }
        return layout.items.indices.filter { i in
            let item = layout.items[i]
            guard item.address != nil, !isShot(i, in: layout) else { return false }
            if parent == nil, let up = item.parent, isShot(up, in: layout) { return true }
            return item.parent == parent
        }
    }

    /// Whether an item is the group the engine makes of a shot's things.
    static func isShot(_ i: Int, in layout: SceneLayout) -> Bool {
        layout.items[i].address.map(ShapeList.isShot) ?? false
    }

    /// The upright box about an outline.
    public static func bounds(_ o: SceneLayout.Outline) -> CGRect {
        let c = o.corners
        let xs = c.map(\.x), ys = c.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }
}
