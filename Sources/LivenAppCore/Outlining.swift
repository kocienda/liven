import Foundation
import LivenKit

/// Convert to Paths: the selected text written as a group of paths, one a glyph, by the engine's `TextPaths`, as one
/// undo step. The engine refuses a font whose file restricts it, and the refusal is shown as it is given.
public enum Outlining {
    public static let name = "Convert to Paths"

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
}
