// The list of shapes an edit works in. A scene writes its shapes as `[[shape]]` at the file's root; a breakdown
// writes every thing in a shot, as `[[shot.<name>.shape]]`, and refuses one outside. So wherever the app adds a
// shape, counts the shapes, orders them or names one by its place, it asks which list: the root's, or a shot's.
// Draw order is an order within one list, and a name is its list's own, so an edit that orders or names works inside
// one list and what spans two is refused.
//
// A shot's things stand in the shot's own space: the frame's, or a split's half's, whose corner is the middle of the
// frame's top for a split on the right and the middle of its left edge for one on the bottom. A point of the frame is
// written less that origin.

import Foundation
import LivenKit

public struct ShapeList: Hashable, Sendable {
    /// The shot whose list this is; nil for the root's.
    public let shot: String?

    public init(shot: String?) { self.shot = shot }

    /// The scene's own list, `shape`.
    public static let root = ShapeList(shot: nil)

    /// What its things are written under: nothing at the root, `shot.<name>` in a shot.
    var base: [SceneFile.Address.Step] { shot.map { [.key("shot"), .key($0)] } ?? [] }

    /// Where the file writes the list: `shape`, or `shot.<name>.shape`.
    public var address: SceneFile.Address { SceneFile.Address(base + [.key("shape")]) }

    /// The list's entry at a place: `shape[3]`, `shot.<name>.shape[3]`.
    public func entry(_ index: Int) -> SceneFile.Address { SceneFile.Address(base + [.key("shape"), .index(index)]) }

    /// The group of the list's things by name: `group.<g>`, `shot.<name>.group.<g>`.
    public func group(_ name: String) -> SceneFile.Address { SceneFile.Address(base + [.key("group"), .key(name)]) }

    /// The list's entries as the file has them.
    public func shapes(in file: SceneFile) -> [[String: Any]] {
        ((file.value(at: address) as? [Any]) ?? []).map { ($0 as? [String: Any]) ?? [:] }
    }

    /// How many shapes the list has.
    public func count(in file: SceneFile) -> Int { (file.value(at: address) as? [Any])?.count ?? 0 }

    /// The list's entries' addresses, in order.
    public func entries(in file: SceneFile) -> [SceneFile.Address] { (0..<count(in: file)).map(entry) }

    /// The groups beside the list, by name, sorted.
    public func groups(in file: SceneFile) -> [String] {
        ((file.value(at: SceneFile.Address(base + [.key("group")])) as? [String: Any]) ?? [:]).keys.sorted()
    }

    /// The list's things: its entries, then its groups.
    public func things(in file: SceneFile) -> [SceneFile.Address] { entries(in: file) + groups(in: file).map(group) }

    // MARK: reading an address

    /// The list and the place an address names, where it is an entry and nothing under it: `shape[<i>]` or
    /// `shot.<name>.shape[<i>]`. Nil for a group and for anything else.
    public static func of(_ address: SceneFile.Address) -> (list: ShapeList, index: Int)? {
        guard let (list, index, rest) = under(address), rest.isEmpty else { return nil }
        return (list, index)
    }

    /// The entry an address is, or is under, with the steps below it: `shape[2].with.color` is entry 2 of the root's
    /// list and `with.color`.
    public static func under(_ address: SceneFile.Address) -> (list: ShapeList, index: Int, rest: [SceneFile.Address.Step])? {
        let steps = address.steps
        if steps.count >= 2, steps[0] == .key("shape"), case .index(let i) = steps[1] { return (.root, i, Array(steps.dropFirst(2))) }
        if steps.count >= 4, steps[0] == .key("shot"), case .key(let shot) = steps[1], steps[2] == .key("shape"), case .index(let i) = steps[3] {
            return (ShapeList(shot: shot), i, Array(steps.dropFirst(4)))
        }
        return nil
    }

    /// Whether an address is an entry of a list, or under one.
    public static func isEntry(_ address: SceneFile.Address) -> Bool { under(address) != nil }

    /// Whether an address is a list itself: `shape`, or `shot.<name>.shape`.
    public static func isList(_ address: SceneFile.Address) -> Bool {
        let steps = address.steps
        if steps.count == 1 { return steps[0] == .key("shape") }
        return steps.count == 3 && steps[0] == .key("shot") && steps[2] == .key("shape")
    }

    /// The name of the group an address names, with its list: `group.<g>` or `shot.<name>.group.<g>` and nothing
    /// under it.
    public static func groupName(_ address: SceneFile.Address) -> (list: ShapeList, name: String)? {
        let steps = address.steps
        if steps.count == 2, steps[0] == .key("group"), case .key(let g) = steps[1] { return (.root, g) }
        if steps.count == 4, steps[0] == .key("shot"), case .key(let shot) = steps[1], steps[2] == .key("group"), case .key(let g) = steps[3] {
            return (ShapeList(shot: shot), g)
        }
        return nil
    }

    /// The list a thing belongs to: an entry's, or a group's.
    public static func list(of address: SceneFile.Address) -> ShapeList? {
        of(address)?.list ?? groupName(address)?.list
    }

    /// Whether an address is a group the file writes: `group.<g>` or `shot.<name>.group.<g>`, or anything under one.
    public static func isGroup(_ address: SceneFile.Address) -> Bool {
        let steps = address.steps
        if steps.first == .key("group") { return steps.count >= 2 }
        return steps.count >= 4 && steps[0] == .key("shot") && steps[2] == .key("group")
    }

    /// Whether an address is a shot's own table, `shot.<name>`, and nothing under it. The engine makes a group of a
    /// shot's things there, which the file does not write as a group.
    public static func isShot(_ address: SceneFile.Address) -> Bool { ShotSelection.isShot(address) }

    // MARK: the lists of a file

    /// Every list the file may write shapes in: the root's, then each shot's in the shots' order.
    public static func all(in file: SceneFile) -> [ShapeList] {
        [.root] + (file.keys(at: "shot") ?? []).map { ShapeList(shot: $0) }
    }

    /// Every list of a scene read as plain values, as `all(in:)` gives them for a file.
    public static func all(in values: [String: Any]) -> [(list: ShapeList, shapes: [[String: Any]])] {
        func tables(_ value: Any?) -> [[String: Any]] { ((value as? [Any]) ?? []).map { ($0 as? [String: Any]) ?? [:] } }
        let shots = (values["shot"] as? [String: Any]) ?? [:]
        return [(.root, tables(values["shape"]))] + shots.keys.sorted().map { name in
            (ShapeList(shot: name), tables((shots[name] as? [String: Any])?["shape"]))
        }
    }

    /// Whether the file is a breakdown: it writes shots.
    public static func hasShots(_ file: SceneFile) -> Bool { !(file.keys(at: "shot") ?? []).isEmpty }

    /// The list a new thing goes into: the root's in a file with no shots, else the list of the shot the video is
    /// in at `time`, which is the shot the Stage shows. Refused in a camera or footage shot, which draws nothing.
    public static func target(in file: SceneFile, breakdown: Breakdown?, at time: Double) -> Result<ShapeList, Placing.Refusal> {
        guard hasShots(file) else { return .success(.root) }
        guard let breakdown, !breakdown.shots.isEmpty else {
            return .failure(Placing.Refusal(message: "The scene's shots do not read: a sprite goes into a shot, so mend the breakdown first"))
        }
        let shot = breakdown.shots[breakdown.shot(at: time)]
        if shot.kind == .camera {
            return .failure(Placing.Refusal(message: "`\(shot.name)` is a camera shot, which Liven draws nothing for: make it a scene, a split, an overlay or a pip in the Breakdown."))
        }
        if shot.kind == .footage {
            return .failure(Placing.Refusal(message: "`\(shot.name)` is a footage shot, whose picture comes from elsewhere and which Liven draws nothing for: make it a scene, a split, an overlay or a pip in the Breakdown."))
        }
        return .success(ShapeList(shot: shot.name))
    }

    // MARK: a shot's space

    /// Where a shot's space starts in the frame: a split's half's corner, the engine's `Breakdown.half`, which is
    /// where it places the shot's own group; the frame's corner for any other.
    public static func origin(of shot: Breakdown.Shot?, width: Double, height: Double) -> (x: Double, y: Double) {
        guard let shot, let half = Breakdown.half(of: shot, width: width, height: height) else { return (0, 0) }
        return (half.minX, half.minY)
    }

    /// The middle of a shot's space, in that space, where Insert puts a new thing: the frame's center, or the
    /// center of a split's half.
    public static func center(of shot: Breakdown.Shot?, width: Double, height: Double) -> (x: Double, y: Double) {
        guard let shot, let half = Breakdown.half(of: shot, width: width, height: height) else { return (width / 2, height / 2) }
        return (half.width / 2, half.height / 2)
    }

    /// The shot a list is, as the breakdown reads it; nil for the root's.
    public func shot(in breakdown: Breakdown?) -> Breakdown.Shot? {
        guard let shot else { return nil }
        return breakdown?.shots.first { $0.name == shot }
    }
}
