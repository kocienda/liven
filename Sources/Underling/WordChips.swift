// Word chips laid out as text wraps: from the left, a row at a time, 8 apart so the gap between two can be clicked, and
// the gap under a point, where a click puts a word in. Phraso's flow, worked out apart from any view so it is tested.
import CoreGraphics

/// One word as a chip shows it.
public struct UnderlingWordChip: Equatable, Sendable {
    public var text: String
    /// The recognizer's word nobody has confirmed, drawn in the caution tone.
    public var heard: Bool
    /// What the host marks the word with, drawn after it: the beats that land on it, for one.
    public var mark: String?

    public init(_ text: String, heard: Bool = false, mark: String? = nil) {
        self.text = text
        self.heard = heard
        self.mark = mark
    }
}

public enum UnderlingWordFlow {
    public static let spacing: CGFloat = 8

    /// Each chip's frame, in a flipped view `width` wide, from chips of these sizes; and the height they take.
    public static func layout(_ sizes: [CGSize], width: CGFloat, inset: CGFloat = 0) -> (frames: [CGRect], height: CGFloat) {
        var frames: [CGRect] = []
        var x = inset, y = inset, rowH: CGFloat = 0
        for s in sizes {
            if x + s.width > width - inset, x > inset { x = inset; y += rowH + spacing; rowH = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
        return (frames, sizes.isEmpty ? 0 : y + rowH + inset)
    }

    /// The gap under `p`: between two chips on a row, or just before the first or after the last on it. `index` is
    /// where a word put in there goes, and `bar` is where the insertion mark is drawn. Nil on a chip or off a row.
    public static func gap(at p: CGPoint, in frames: [CGRect]) -> (index: Int, bar: CGRect)? {
        let row = frames.indices.filter { frames[$0].minY <= p.y && p.y <= frames[$0].maxY }
        guard let first = row.first, let last = row.last, !row.contains(where: { frames[$0].contains(p) }) else { return nil }
        let x: CGFloat, index: Int
        if p.x < frames[first].minX {
            (x, index) = (frames[first].minX - spacing / 2, first)
        } else if p.x > frames[last].maxX {
            guard p.x <= frames[last].maxX + spacing + 4 else { return nil }
            (x, index) = (frames[last].maxX + spacing / 2, last + 1)
        } else {
            guard let next = row.first(where: { frames[$0].minX > p.x }) else { return nil }
            (x, index) = ((frames[next - 1].maxX + frames[next].minX) / 2, next)
        }
        let top = row.map { frames[$0].minY }.min()!, bottom = row.map { frames[$0].maxY }.max()!
        return (index, CGRect(x: (x - 1).rounded(), y: top, width: 2, height: bottom - top))
    }
}
