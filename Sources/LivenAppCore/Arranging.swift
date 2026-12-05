// The commands that take whole `[[shape]]` entries: Delete, which removes them with their notes; Duplicate, which
// copies them, as written, to the end of the file, where they draw over everything; and Arrange, which moves them in
// the file, since the order of the entries is the order they are drawn in unless a `z` says otherwise: a thing that
// gives a `z`, or a `frame.z`, is drawn in front or behind by it whatever its place in the file, and Arrange says so
// (`depthNote`). A cast member's use is one entry and is taken like a shape. A group is a table and its shapes are
// entries spread through the file, so these commands take no group; with one selected they are not offered.
//
// Each returns the edit, made through the one edit path, and where the selected entries are in the file it makes,
// so the selection follows them.

import LivenKit

public enum Arranging {
    /// What the app says when a thing it moves in the file gives a `z` or a `frame.z`, the first of `addresses` that
    /// does, named by its `id`, its group's name or its address: its entry moved, and its `z` still decides where it
    /// is drawn. Nil when none gives one.
    public static func depthNote(_ addresses: [SceneFile.Address], in file: SceneFile) -> String? {
        for a in addresses {
            let own = file.value(at: SceneFile.Address(a.steps + [.key("z")])) != nil
            let framed = file.value(at: SceneFile.Address(a.steps + [.key("frame"), .key("z")])) != nil
            guard own || framed else { continue }
            var name = a.description
            if let id = (file.value(at: a) as? [String: Any])?["id"] as? String {
                name = id
            } else if a.steps.count == 2, case .key("group") = a.steps[0], case .key(let g) = a.steps[1] {
                name = g
            }
            return "`\(name)` is drawn in front or behind by its `z`: its entry moved in the file, and its `z` still decides where it is drawn"
        }
        return nil
    }

    /// Arrange's four commands.
    public enum Order: CaseIterable {
        case bringForward, sendBackward, bringToFront, sendToBack

        public var name: String {
            switch self {
            case .bringForward: return "Bring Forward"
            case .sendBackward: return "Send Backward"
            case .bringToFront: return "Bring to Front"
            case .sendToBack: return "Send to Back"
            }
        }
    }

    /// The places of the shape entries at `addresses` in their list, in order, or nil when any is not an entry or
    /// they are not all of one list: the scene's `[[shape]]`, or one shot's.
    public static func entries(_ addresses: [SceneFile.Address]) -> [Int]? {
        guard let lists = byList(addresses), lists.count == 1 else { return nil }
        return lists[0].places
    }

    /// The one list the entries at `addresses` are in, where they are entries of one.
    public static func list(of addresses: [SceneFile.Address]) -> ShapeList? {
        guard let lists = byList(addresses), lists.count == 1 else { return nil }
        return lists[0].list
    }

    /// The entries at `addresses` list by list, each list's places in order, or nil when any is not an entry.
    static func byList(_ addresses: [SceneFile.Address]) -> [(list: ShapeList, places: [Int])]? {
        guard !addresses.isEmpty else { return nil }
        var out: [(list: ShapeList, places: [Int])] = []
        for a in addresses {
            guard let (list, n) = ShapeList.of(a) else { return nil }
            if let k = out.firstIndex(where: { $0.list == list }) { out[k].places.append(n) } else { out.append((list, [n])) }
        }
        return out.map { ($0.list, $0.places.sorted()) }
    }

    /// What Duplicate, Arrange and a row's reorder say of things in two lists.
    public static let acrossShots = "These sprites are in different shots: arrange one shot's at a time."

    static func refusal(_ addresses: [SceneFile.Address]) -> Placing.Refusal {
        if let lists = byList(addresses), lists.count > 1 { return Placing.Refusal(message: acrossShots) }
        let group = addresses.first { ShapeList.of($0) == nil }.map { "`\($0)` is a group: " } ?? ""
        return Placing.Refusal(message: group + "Delete, Duplicate and Arrange take shapes, which are `[[shape]]` entries")
    }

    /// The entries removed, each with its note, each from its own list.
    public static func delete(_ addresses: [SceneFile.Address]) -> Result<Edit, Placing.Refusal> {
        guard let lists = byList(addresses) else { return .failure(refusal(addresses)) }
        return .success(Edit("Delete", needs: addresses) { file in
            for (list, places) in lists {
                for i in places.reversed() { try file.delete(at: list.entry(i)) }
            }
        })
    }

    /// The entries copied as written, in their order, after their list's last entry. A copy says no `id`, which names
    /// one thing only; everything placed on the original stays on it.
    public static func duplicate(_ addresses: [SceneFile.Address], in file: SceneFile) -> Result<(Edit, [SceneFile.Address]), Placing.Refusal> {
        guard let n = entries(addresses), let list = list(of: addresses), file.value(at: list.address) is [Any] else { return .failure(refusal(addresses)) }
        let count = list.count(in: file)
        let copies = n.indices.map { list.entry(count + $0) }
        let edit = Edit("Duplicate", needs: addresses) { file in
            for i in n { try file.duplicate(list.entry(i)) }
            for c in copies where file.value(at: c + "id") != nil { try file.remove(at: c + "id") }
        }
        return .success((edit, copies))
    }

    /// The entries moved in the file. Forward and backward move each one place past its neighbor that is not
    /// selected; to the front and to the back move them all to the end or the start, keeping their order.
    public static func arrange(_ order: Order, _ addresses: [SceneFile.Address], in file: SceneFile) -> Result<(Edit, [SceneFile.Address]), Placing.Refusal> {
        guard let n = entries(addresses), let shapes = list(of: addresses), file.value(at: shapes.address) is [Any] else { return .failure(refusal(addresses)) }
        let count = shapes.count(in: file)
        let selected = Set(n)
        var list = Array(0..<count)
        // The moves, each of one selected entry: an entry moved past the ones it passes leaves every table and
        // section comment between entries where it was.
        var moves: [(from: Int, to: Int)] = []
        func move(_ from: Int, _ to: Int) {
            if from == to { return }
            moves.append((from, to))
            list.insert(list.remove(at: from), at: to)
        }
        switch order {
        case .bringToFront:
            for (k, i) in n.enumerated() { move(i - k, count - 1) }
        case .sendToBack:
            for (k, i) in n.enumerated() { move(i, k) }
        case .bringForward:
            for p in list.indices.reversed() where selected.contains(list[p]) && p + 1 < list.count && !selected.contains(list[p + 1]) {
                move(p, p + 1)
            }
        case .sendBackward:
            for p in list.indices where selected.contains(list[p]) && p > 0 && !selected.contains(list[p - 1]) {
                move(p, p - 1)
            }
        }
        let goal = list, steps = moves
        let edit = Edit(order.name, needs: addresses) { file in
            for m in steps { try file.move(shapes.entry(m.from), to: m.to) }
        }
        return .success((edit, goal.indices.filter { selected.contains(goal[$0]) }.map(shapes.entry)))
    }
}
