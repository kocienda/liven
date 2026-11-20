// The commands that take whole `[[shape]]` entries: Delete, which removes them with their notes; Duplicate, which
// copies them, as written, to the end of the file, where they draw over everything; and Arrange, which moves them in
// the file, since the order of the entries is the order they are drawn in. A prop's use is one entry and is taken
// like a shape. A group is a table and its shapes are entries spread through the file, so these commands take no
// group; with one selected they are not offered.
//
// Each returns the edit, made through the one edit path, and where the selected entries are in the file it makes,
// so the selection follows them.

import LivenKit

public enum Arranging {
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

    /// The places in the file of the `[[shape]]` entries at `addresses`, in order, or nil when any is not one.
    public static func entries(_ addresses: [SceneFile.Address]) -> [Int]? {
        guard !addresses.isEmpty else { return nil }
        var out: [Int] = []
        for a in addresses {
            guard a.steps.count == 2, a.steps[0] == .key("shape"), case .index(let n) = a.steps[1] else { return nil }
            out.append(n)
        }
        return out.sorted()
    }

    static func refusal(_ addresses: [SceneFile.Address]) -> Placing.Refusal {
        let group = addresses.first { entries([$0]) == nil }.map { "`\($0)` is a group: " } ?? ""
        return Placing.Refusal(message: group + "Delete, Duplicate and Arrange take shapes, which are `[[shape]]` entries")
    }

    static func address(_ n: Int) -> SceneFile.Address { SceneFile.Address([.key("shape"), .index(n)]) }

    /// The entries removed, each with its note.
    public static func delete(_ addresses: [SceneFile.Address]) -> Result<Edit, Placing.Refusal> {
        guard let n = entries(addresses) else { return .failure(refusal(addresses)) }
        return .success(Edit("Delete", needs: addresses) { file in
            for i in n.reversed() { try file.delete(at: address(i)) }
        })
    }

    /// The entries copied as written, in their order, after the file's last entry. A copy says no `id`, which names
    /// one thing only; everything placed on the original stays on it.
    public static func duplicate(_ addresses: [SceneFile.Address], in file: SceneFile) -> Result<(Edit, [SceneFile.Address]), Placing.Refusal> {
        guard let n = entries(addresses), let count = (file.value(at: "shape") as? [Any])?.count else { return .failure(refusal(addresses)) }
        let copies = n.indices.map { address(count + $0) }
        let edit = Edit("Duplicate", needs: addresses) { file in
            for i in n { try file.duplicate(address(i)) }
            for c in copies where file.value(at: c + "id") != nil { try file.remove(at: c + "id") }
        }
        return .success((edit, copies))
    }

    /// The entries moved in the file. Forward and backward move each one place past its neighbour that is not
    /// selected; to the front and to the back move them all to the end or the start, keeping their order.
    public static func arrange(_ order: Order, _ addresses: [SceneFile.Address], in file: SceneFile) -> Result<(Edit, [SceneFile.Address]), Placing.Refusal> {
        guard let n = entries(addresses), let count = (file.value(at: "shape") as? [Any])?.count else { return .failure(refusal(addresses)) }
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
            for m in steps { try file.move(address(m.from), to: m.to) }
        }
        return .success((edit, goal.indices.filter { selected.contains(goal[$0]) }.map(address)))
    }
}
