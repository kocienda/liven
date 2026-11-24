// Where a drag snaps: to the frame's edges and center lines, and to the edges and centers of everything else that is
// drawn, each axis on its own, when one of the dragged box's edges or its center comes within reach of one. A guide is
// drawn along each line a drag snapped to. What is dragged never snaps to itself, to what is inside it or to the
// groups it is in, whose boxes it is part of.

import CoreGraphics
import LivenKit

public enum Snapping {
    /// A line a drag snapped to: an upright one at `x = at`, or a level one at `y = at`, in frame pixels.
    public struct Guide: Equatable {
        public enum Axis: Equatable { case x, y }
        public let axis: Axis
        public let at: Double

        public init(_ axis: Axis, _ at: Double) {
            self.axis = axis
            self.at = at
        }
    }

    /// The lines of the frame and of everything drawn but the things at `dragged` and their kin, on each axis.
    public static func lines(in layout: SceneLayout, except dragged: [Int]) -> (xs: [Double], ys: [Double]) {
        var xs = [0, layout.width / 2, layout.width], ys = [0, layout.height / 2, layout.height]
        for (i, item) in layout.items.enumerated() where item.drawn && !kin(i, dragged, layout) {
            guard let o = item.outline else { continue }
            let b = Selection.bounds(o)
            xs += [Double(b.minX), Double(b.midX), Double(b.maxX)]
            ys += [Double(b.minY), Double(b.midY), Double(b.maxY)]
        }
        return (xs, ys)
    }

    /// Whether item `i` is one of `dragged`, inside one of them, or a group one of them is in.
    static func kin(_ i: Int, _ dragged: [Int], _ layout: SceneLayout) -> Bool {
        func up(_ j: Int) -> [Int] {
            var chain = [j]
            while let next = layout.items[chain.last!].use ?? layout.items[chain.last!].parent { chain.append(next) }
            return chain
        }
        let mine = up(i)
        return dragged.contains { d in mine.contains(d) || up(d).contains(i) }
    }

    /// A box moved by `dx`, `dy`, snapped on each axis: the move that puts the nearest of its edges and center on a
    /// line within `reach`, and the guides along the lines it went to. Off reach, the move is as given.
    public static func move(_ box: CGRect, dx: Double, dy: Double, to lines: (xs: [Double], ys: [Double]), reach: Double) -> (dx: Double, dy: Double, guides: [Guide]) {
        var guides: [Guide] = []
        let sx = nearest([Double(box.minX), Double(box.midX), Double(box.maxX)].map { $0 + dx }, lines.xs, reach)
        let sy = nearest([Double(box.minY), Double(box.midY), Double(box.maxY)].map { $0 + dy }, lines.ys, reach)
        if let sx { guides.append(Guide(.x, sx.line)) }
        if let sy { guides.append(Guide(.y, sy.line)) }
        return (dx + (sx?.by ?? 0), dy + (sy?.by ?? 0), guides)
    }

    /// A point dragged (a sizing handle) snapped on each axis to a line within `reach`.
    public static func point(x: Double, y: Double, to lines: (xs: [Double], ys: [Double]), reach: Double) -> (x: Double, y: Double, guides: [Guide]) {
        var guides: [Guide] = []
        let sx = nearest([x], lines.xs, reach), sy = nearest([y], lines.ys, reach)
        if let sx { guides.append(Guide(.x, sx.line)) }
        if let sy { guides.append(Guide(.y, sy.line)) }
        return (x + (sx?.by ?? 0), y + (sy?.by ?? 0), guides)
    }

    /// The nearest pairing of one of `points` with one of `lines` within `reach`: the line, and how far the point
    /// moves to it.
    static func nearest(_ points: [Double], _ lines: [Double], _ reach: Double) -> (line: Double, by: Double)? {
        var best: (line: Double, by: Double)?
        for p in points {
            for l in lines where abs(l - p) <= reach && abs(l - p) < abs(best?.by ?? .infinity) {
                best = (l, l - p)
            }
        }
        return best
    }
}
