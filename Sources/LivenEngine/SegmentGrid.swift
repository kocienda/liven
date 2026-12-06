import CoreGraphics

/// A stroke's middle line as a uniform grid of its segments, so a vertex finds its nearest segment by looking in the
/// cells around it rather than at every segment (`Tessellator.screenStroke`). Its answer is the search's exactly: the
/// same distance worked out the same way, and on a tie the segment first in the list.
///
/// The grid holds about one cell a segment over the line's bounds, each segment listed in every cell its bounds
/// touch. A search walks rings of cells out from the vertex's own and stops once the next ring is farther than the
/// nearest segment found, since a segment in no cell walked lies at least that far away.
package struct SegmentGrid {
    package typealias Segment = (a: CGPoint, b: CGPoint)

    let segments: [Segment]
    let minX: CGFloat, minY: CGFloat, cell: CGFloat
    let columns: Int, rows: Int
    /// The segments of cell `i` are `items[starts[i] ..< starts[i + 1]]`, cells row by row.
    let starts: [Int]
    let items: [Int32]

    package init(_ segments: [Segment]) {
        self.segments = segments
        var minX = CGFloat.infinity, minY = CGFloat.infinity, maxX = -CGFloat.infinity, maxY = -CGFloat.infinity
        for (a, b) in segments {
            minX = min(minX, a.x, b.x); maxX = max(maxX, a.x, b.x)
            minY = min(minY, a.y, b.y); maxY = max(maxY, a.y, b.y)
        }
        if !(minX.isFinite && minY.isFinite && maxX.isFinite && maxY.isFinite) { minX = 0; minY = 0; maxX = 0; maxY = 0 }
        let n = CGFloat(max(segments.count, 1))
        let w = maxX - minX, h = maxY - minY
        // About one cell a segment, and never more than one more column or row than there are segments.
        let cell = max((w * h / n).squareRoot(), max(w, h) / n, 1e-9)
        let columns = min(Int(w / cell) + 1, segments.count + 1), rows = min(Int(h / cell) + 1, segments.count + 1)
        self.minX = minX; self.minY = minY; self.cell = cell; self.columns = columns; self.rows = rows

        func column(_ x: CGFloat) -> Int { min(max(Int(((x - minX) / cell).rounded(.down)), 0), columns - 1) }
        func row(_ y: CGFloat) -> Int { min(max(Int(((y - minY) / cell).rounded(.down)), 0), rows - 1) }
        var counts = [Int](repeating: 0, count: columns * rows + 1)
        for (a, b) in segments {
            for r in row(min(a.y, b.y)) ... row(max(a.y, b.y)) {
                for c in column(min(a.x, b.x)) ... column(max(a.x, b.x)) { counts[r * columns + c + 1] += 1 }
            }
        }
        for i in 1 ..< counts.count { counts[i] += counts[i - 1] }
        var fill = counts, items = [Int32](repeating: 0, count: counts[counts.count - 1])
        for (k, (a, b)) in segments.enumerated() {
            for r in row(min(a.y, b.y)) ... row(max(a.y, b.y)) {
                for c in column(min(a.x, b.x)) ... column(max(a.x, b.x)) {
                    items[fill[r * columns + c]] = Int32(k)
                    fill[r * columns + c] += 1
                }
            }
        }
        starts = counts
        self.items = items
    }

    /// The point of `segment` nearest `v`, and the square of its distance.
    @inline(__always)
    package static func foot(_ v: CGPoint, _ segment: Segment) -> (CGPoint, CGFloat) {
        let (a, b) = segment
        let ex = b.x - a.x, ey = b.y - a.y
        let length2 = ex * ex + ey * ey
        var s: CGFloat = 0
        if length2 > 0 { s = min(1, max(0, ((v.x - a.x) * ex + (v.y - a.y) * ey) / length2)) }
        let p = CGPoint(x: a.x + ex * s, y: a.y + ey * s)
        return (p, (v.x - p.x) * (v.x - p.x) + (v.y - p.y) * (v.y - p.y))
    }

    /// The index of the segment nearest `v`, the first in the list on a tie, found by asking every one.
    package static func nearest(_ v: CGPoint, among segments: [Segment]) -> Int {
        var best = CGFloat.infinity, found = 0
        for (k, segment) in segments.enumerated() {
            let dist = foot(v, segment).1
            if dist < best { best = dist; found = k }
        }
        return found
    }

    /// The index of the segment nearest `v`, the first in the list on a tie: `nearest(_:among:)`'s answer.
    package func nearest(_ v: CGPoint) -> Int {
        // The vertex's cell, or the nearest one to it where it stands outside the grid.
        func clamp(_ value: CGFloat, _ count: Int) -> Int {
            guard value.isFinite else { return 0 }
            return Int(min(max(value.rounded(.down), 0), CGFloat(count - 1)))
        }
        let cx = clamp((v.x - minX) / cell, columns), cy = clamp((v.y - minY) / cell, rows)
        let last = max(cx, columns - 1 - cx, cy, rows - 1 - cy)
        var best = CGFloat.infinity, found = -1
        func look(_ c: Int, _ r: Int) {
            guard c >= 0, c < columns, r >= 0, r < rows else { return }
            let i = r * columns + c
            for j in starts[i] ..< starts[i + 1] {
                let k = Int(items[j])
                let dist = SegmentGrid.foot(v, segments[k]).1
                if dist < best || (dist == best && k < found) { best = dist; found = k }
            }
        }
        var ring = 0
        while true {
            if ring == 0 {
                look(cx, cy)
            } else {
                for c in cx - ring ... cx + ring { look(c, cy - ring); look(c, cy + ring) }
                for r in cy - ring + 1 ... cy + ring - 1 { look(cx - ring, r); look(cx + ring, r) }
            }
            if ring >= last { break }
            // Every segment not yet seen lies in a cell outside the square walked, so at least as far from the vertex
            // as the nearest of that square's sides with cells beyond it.
            if found >= 0 {
                var gap = CGFloat.infinity
                if cx - ring > 0 { gap = min(gap, v.x - (minX + CGFloat(cx - ring) * cell)) }
                if cx + ring < columns - 1 { gap = min(gap, minX + CGFloat(cx + ring + 1) * cell - v.x) }
                if cy - ring > 0 { gap = min(gap, v.y - (minY + CGFloat(cy - ring) * cell)) }
                if cy + ring < rows - 1 { gap = min(gap, minY + CGFloat(cy + ring + 1) * cell - v.y) }
                // Less a hair, so a point the rounding put in a cell a little short of its side is still counted.
                gap -= cell * 1e-9
                if gap > 0, gap * gap > best { break }
            }
            ring += 1
        }
        return max(found, 0)
    }
}
