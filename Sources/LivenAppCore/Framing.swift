// The Arrange pane's "In Each Frame": a thing's `frame` formulas, each worked out in every frame from `t`, `pose`
// and where other things stand, shown and edited as text. A formula has no start and no end, so it is never a bar or
// a handle; the pane edits the ones the file writes, and the text or the assistant adds a new one.

import Foundation
import LivenKit

public enum Framing {
    /// The keys a `frame` takes, in the order they are shown: a group is sized by `scale`, so it has no `size`.
    public static func keys(group: Bool) -> [String] {
        group ? Scene.frameKeys.filter { $0 != "size" } : Scene.frameKeys
    }

    /// A key's label in the pane, in the words the Arrange panes use.
    public static func label(_ key: String) -> String {
        switch key {
        case "at": return "Position"
        case "size": return "Size"
        case "tilt": return "Angle"
        case "opacity": return "Opacity"
        default: return key
        }
    }

    /// The `frame` formulas the thing at `address` has, in the pane's order, with their text: each key its own, or
    /// for a shape that is `like` a template, the template's where it writes none, as the scene merges the two.
    public static func formulas(of address: SceneFile.Address, file: SceneFile) -> [(key: String, text: String)] {
        let group = address.steps.first == .key("group")
        return keys(group: group).compactMap { key in (Placing.current(address + "frame" + key, file) as? String).map { (key, $0) } }
    }

    /// The edit text typed for `key` makes, written on the thing's own entry: a formula sets it, and empty text
    /// removes it, and `frame` with it once nothing is left. Text that is no formula is refused.
    public static func set(_ key: String, typed: String, of address: SceneFile.Address) -> Result<Edit, Placing.Refusal> {
        let text = typed.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty {
            guard text.hasPrefix("=") else {
                return .failure(Placing.Refusal(message: "`\(text)`: a formula read in each frame starts with `=`"))
            }
            do { try Bingo.parse(text) } catch {
                return .failure(Placing.Refusal(message: "`\(text)` is not a formula: \(error)"))
            }
        }
        let frame = address + "frame"
        return .success(Edit("Formula", needs: [address]) { file in
            if text.isEmpty {
                guard file.value(at: frame + key) != nil else { return }
                try file.remove(at: frame + key)
                if let left = file.value(at: frame) as? [String: Any], left.isEmpty { try file.remove(at: frame) }
            } else if file.value(at: frame) == nil {
                try file.set([key: text], at: frame)
            } else {
                try file.set(text, at: frame + key)
            }
        })
    }
}
