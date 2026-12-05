// Draw order by dragging a row of the timeline's names column up or down among its siblings. The rows stand in the
// file's order, which is the draw order unless a `z` says otherwise, the first drawn first and under the rest; so a
// row dropped among its siblings moves its `[[shape]]` entry to stand there, and a group's row moves every entry of
// the group, at any depth, together, keeping their order; a thing that gives a `z` is still drawn where its `z` puts
// it, which the app says (`Arranging.depthNote`). A row moves only among the rows of its own group: a thing goes into
// or out of a group by its `in`. A locked row does not move. The move is one edit and one undo step, made of moves of
// single entries as Arrange's are, so the comments between entries stay where they were.

import LivenKit

public enum TimelineReordering {
    /// Where a dragged row is dropped: before a sibling's row, or after it and everything in it.
    public enum Place: Equatable {
        case before(SceneFile.Address)
        case after(SceneFile.Address)

        public var target: SceneFile.Address {
            switch self {
            case .before(let a), .after(let a): return a
            }
        }
    }

    /// The place a row dragged to `gap` lands, the gap between `rows[gap - 1]` and `rows[gap]` of the rows shown: the
    /// sibling under the gap, or the sibling the gap closes, which may be a group open above it. Nil where the gap is
    /// outside the row's group, the row is locked, or the drop would leave it where it is.
    public static func place(of dragged: TimelineRow, at gap: Int, in rows: [TimelineRow]) -> Place? {
        // A shot's row does not drag: the shots' order is the Shots tab's list's.
        guard !dragged.locked, dragged.copy == nil, dragged.shot == nil, gap >= 0, gap <= rows.count else { return nil }
        let siblings = rows.filter { $0.parent == dragged.parent }.map(\.address)
        guard let mine = siblings.firstIndex(of: dragged.address) else { return nil }
        var found: Place?
        if gap < rows.count, rows[gap].parent == dragged.parent {
            found = .before(rows[gap].address)
        } else {
            var k = gap - 1
            while k >= 0, rows[k].depth >= dragged.depth {
                if rows[k].parent == dragged.parent {
                    found = .after(rows[k].address)
                    break
                }
                k -= 1
            }
        }
        guard let found, let at = siblings.firstIndex(of: found.target), at != mine else { return nil }
        switch found {
        case .before: return at == mine + 1 ? nil : found
        case .after: return at == mine - 1 ? nil : found
        }
    }

    /// The shape entries a row stands for, as places in their list, in the file's order: a shape's or a cast member's use's
    /// own; a group's, every shape in it at any depth. `rows` are all the rows, in their order.
    public static func entries(of row: TimelineRow, in rows: [TimelineRow]) -> [Int] {
        guard let i = rows.firstIndex(of: row) else { return [] }
        if let n = Arranging.entries([row.address]) { return n }
        var out: [Int] = []
        for r in rows[(i + 1)...] {
            if r.depth <= row.depth { break }
            if let n = Arranging.entries([r.address]) { out += n }
        }
        return out.sorted()
    }

    /// The edit that moves the dragged row's entries to `place`, and the row's address after it. Refused for a
    /// locked row, a target that is not a sibling in the same group, and a group with no shapes.
    public static func move(_ dragged: TimelineRow, to place: Place, rows: [TimelineRow], in file: SceneFile) -> Result<(Edit, SceneFile.Address), Placing.Refusal> {
        if dragged.locked { return .failure(Placing.Refusal(message: "`\(dragged.address)` is locked: unlock it with its lock to move it")) }
        if dragged.copy != nil { return .failure(Placing.Refusal(message: "a copy stands where its written shape does: drag the written shape's row")) }
        guard let target = rows.first(where: { $0.address == place.target }), target.address != dragged.address else {
            return .failure(Placing.Refusal(message: "There is no row `\(place.target)` to move `\(dragged.address)` by"))
        }
        guard target.parent == dragged.parent else {
            return .failure(Placing.Refusal(message: "`\(dragged.address)` moves among the rows of its own group: its `in` puts it in another"))
        }
        let moving = entries(of: dragged, in: rows), by = entries(of: target, in: rows)
        // Draw order is an order within one list: the scene's own shapes, or one shot's.
        guard let shapes = ShapeList.list(of: dragged.address), ShapeList.list(of: target.address) == shapes else {
            return .failure(Placing.Refusal(message: Arranging.acrossShots))
        }
        guard !moving.isEmpty, !by.isEmpty, file.value(at: shapes.address) is [Any] else {
            let empty = moving.isEmpty ? dragged.address : target.address
            return .failure(Placing.Refusal(message: "`\(empty)` has no shapes in it, so it has no place in the draw order"))
        }
        let count = shapes.count(in: file)
        // The order wanted: the dragged entries taken out, and put back together before the target's first entry,
        // or before the next sibling's first entry after the target, else after the target's last.
        let taken = Set(moving)
        var goal = (0..<count).filter { !taken.contains($0) }
        let at: Int
        switch place {
        case .before:
            at = goal.firstIndex(of: by[0]) ?? 0
        case .after:
            let siblings = rows.filter { $0.parent == dragged.parent && $0.address != dragged.address }
            let next = siblings.firstIndex { $0.address == target.address }.flatMap { i in i + 1 < siblings.count ? siblings[i + 1] : nil }
            if let first = next.map({ entries(of: $0, in: rows) })?.first, let p = goal.firstIndex(of: first) {
                at = p
            } else {
                at = (goal.firstIndex(of: by.last!) ?? goal.count - 1) + 1
            }
        }
        goal.insert(contentsOf: moving, at: at)

        // The moves of single entries that make it, each as `SceneFile.move` makes one.
        var list = Array(0..<count), steps: [(from: Int, to: Int)] = []
        for p in goal.indices where list[p] != goal[p] {
            let from = list.firstIndex(of: goal[p])!
            steps.append((from, p))
            list.insert(list.remove(at: from), at: p)
        }
        let after = Arranging.entries([dragged.address]) != nil ? shapes.entry(goal.firstIndex(of: moving[0])!) : dragged.address
        let edit = Edit("Reorder", needs: [dragged.address]) { file in
            for m in steps { try file.move(shapes.entry(m.from), to: m.to) }
        }
        return .success((edit, after))
    }
}
