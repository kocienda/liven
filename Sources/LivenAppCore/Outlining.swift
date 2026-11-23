import Foundation
import LivenKit

/// Convert to Paths: the selected text written as a group of paths, one a glyph, by the engine's `TextPaths`, as one
/// undo step; and Convert to Pen Path: a text written by hand given its pen path as a hidden `path` it traces, by the
/// engine's `PenPaths`, as one undo step. The engine refuses a font whose file restricts it, for either, and the
/// refusal is shown as it is given.
public enum Outlining {
    public static let name = "Convert to Paths"
    public static let penName = PenPaths.name

    /// The one text the command takes: a selection of a single `[[shape]]` entry whose kind is `text`, its own or
    /// its template's. Nil for any other selection.
    public static func text(_ addresses: [SceneFile.Address], in file: SceneFile) -> SceneFile.Address? {
        guard addresses.count == 1, let n = Arranging.entries(addresses)?.first, let shape = file.value(at: addresses[0]) as? [String: Any] else { return nil }
        var kind = shape["kind"] as? String
        if kind == nil, let like = shape["like"] as? String {
            kind = file.value(at: SceneFile.Address([.key("template"), .key(like), .key("kind")])) as? String
        }
        return kind == "text" ? SceneFile.Address([.key("shape"), .index(n)]) : nil
    }

    /// The edit that converts the text at `address`, as `drawing`, the scene read from `file`, sets it; the group's
    /// address, which the window selects; and the line to show. Throws the engine's refusal.
    public static func convert(_ address: SceneFile.Address, in file: SceneFile, drawing: Drawing) throws -> (Edit, SceneFile.Address, String) {
        let paths = try TextPaths(address, in: file, drawing: drawing)
        let edit = Edit(name, needs: [address]) { file in try paths.apply(to: &file) }
        return (edit, paths.address, paths.report)
    }

    /// The one text Convert to Pen Path takes: the one text `text(_:in:)` takes, where the scene writes it by hand
    /// (`pen = "hand"`, or `handwrite`). Nil for any other selection.
    public static func handText(_ addresses: [SceneFile.Address], in file: SceneFile, drawing: Drawing?) -> SceneFile.Address? {
        guard let address = text(addresses, in: file), let scene = drawing as? Scene else { return nil }
        return scene.writesByHand(address) ? address : nil
    }

    /// The edit that writes the pen path of the text at `address`; the text's address once written, which the
    /// window keeps selected; and the line to show. Throws the engine's refusal.
    public static func convertToPen(_ address: SceneFile.Address, in file: SceneFile, drawing: Drawing) throws -> (Edit, SceneFile.Address, String) {
        let pen = try PenPaths(address, in: file, drawing: drawing)
        let edit = Edit(penName, needs: [address]) { file in try pen.apply(to: &file) }
        return (edit, pen.text, pen.report)
    }
}
