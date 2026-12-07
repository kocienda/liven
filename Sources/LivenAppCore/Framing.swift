// The Arrange pane's "In Each Frame": a thing's `frame` formulas, each worked out in every frame from `t`, `pose`
// and where other things stand, shown and edited as text. A formula has no start and no end, so it is never a bar or
// a handle; the pane edits the ones the file writes, and the text or the assistant adds a new one.

import Foundation
import LivenKit

public enum Framing {
    /// The keys In Each Frame shows, in the order they are shown: the `frame` keys a group takes, or a shape of
    /// `kind`, as the engine reads them. A group is sized by `scale`, so it has no `size`.
    public static func keys(group: Bool, kind: String? = nil) -> [String] {
        Scene.frameKeys(group: group, kind: group ? nil : kind)
    }

    /// The kind of the shape at `address`: its own `kind`, or its template's where it is `like` one; nil for a group.
    public static func kind(of address: SceneFile.Address, file: SceneFile) -> String? {
        guard !ShapeList.isGroup(address), let shape = file.value(at: address) as? [String: Any] else { return nil }
        if let kind = shape["kind"] as? String { return kind }
        guard let like = shape["like"] as? String else { return nil }
        return file.value(at: SceneFile.Address([.key("template"), .key(like), .key("kind")])) as? String
    }

    /// A key's label in the pane, in the words the Arrange panes use.
    public static func label(_ key: String) -> String {
        switch key {
        case "at": return "Position"
        case "size": return "Size"
        case "tilt": return "Angle"
        case "opacity": return "Opacity"
        case "scale": return "Scale"
        case "skew": return "Skew"
        case "color": return "Color"
        case "stroke": return "Stroke"
        case "stroke_width": return "Stroke Width"
        case "radius": return "Radius"
        case "draw": return "Drawn"
        case "text": return "Text"
        case "z": return "Depth"
        case "from": return "From"
        case "to": return "To"
        case "width": return "Width"
        case "swell": return "Swell"
        case "through": return "Points"
        case "depth": return "Depth in World"
        case "glow": return "Glow"
        default: return key
        }
    }

    /// What In Each Frame shows under a formula: its value at the playhead, or, when the scene does not read
    /// because this formula breaks, the message `liven check` prints for it.
    public enum Shown: Equatable {
        case value(String)
        case broken(String)
    }

    /// `key`'s formula of the thing at `address`, at `t`: the value the drawing's run holds for that frame, `—` where
    /// the thing is not in the frame. With a `failure`, the scene's last reading is not the file's, so a value is
    /// shown for none: the failure is shown under the formula it names, and nothing under the rest. A thing an
    /// `each` copies shows its first copy.
    public static func now(_ key: String, of address: SceneFile.Address, drawing: Drawing?, at t: Double, failure: String?) -> Shown? {
        if let failure {
            return failure.hasPrefix("`\(address + "frame" + key)`") ? .broken(failure) : nil
        }
        guard let run = drawing?.run(of: .address(address, copy: nil), key: key) else { return nil }
        return .value(run.value(at: t).map(text) ?? "—")
    }

    /// A simulated thing's values at `t`, under its formulas: its place and velocity in the frame's space, then each
    /// `state` value by its name, `—` before its handover or where the bake has not reached. Empty for a thing not
    /// simulated, from its `until` on, when the simulation has let it go, and while the scene does not read.
    public static func simulated(_ address: SceneFile.Address, drawing: Drawing?, at t: Double, failure: String?) -> [(label: String, text: String)] {
        let thing = RunThing.address(address, copy: nil)
        guard failure == nil, let drawing, let keys = drawing.runKeys(of: thing), keys.simulated else { return [] }
        if let until = keys.until, t >= until - 1e-9 { return [] }
        return (Scene.simulatedKeys + keys.states).map { key in
            let label = key == "place" ? "Place" : key == "velocity" ? "Velocity" : key
            return (label, drawing.run(of: thing, key: key)?.value(at: t).map(text) ?? "—")
        }
    }

    /// A value as the pane shows it: to two places, a point as `[x, y]`, as `liven trace` prints it.
    public static func text(_ value: Bingo.Value) -> String {
        ValueText.short(value)
    }

    /// The `frame` formulas the thing at `address` has, in the pane's order, with their text: each key its own, or
    /// for a shape that is `like` a template, the template's where it writes none, as the scene merges the two.
    public static func formulas(of address: SceneFile.Address, file: SceneFile) -> [(key: String, text: String)] {
        let group = ShapeList.isGroup(address)
        return keys(group: group, kind: kind(of: address, file: file)).compactMap { key in (Placing.current(address + "frame" + key, file) as? String).map { (key, $0) } }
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
