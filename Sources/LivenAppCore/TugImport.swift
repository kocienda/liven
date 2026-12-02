// Insert ▸ Diagram from Tug…: a Tug transcript exported as markdown, read by the engine's `TugDiagrams` with no Tug
// code, tool or checkout, its drawable figures listed by title and one of them written into the scene as a
// `[[diagram]]` at the center of the space a new thing goes into, sized to that space less `TugDiagrams.margin`,
// its `id` a name the scene does not have, as one undo step. A file with no figure to draw inserts nothing, and the
// bar names each figure it could not draw. It sits beside `Dropping`'s SVG import, the other file the window
// converts once into the scene.

import Foundation
import LivenKit

public enum TugImport {
    /// The undo step's name, which is the menu item's title less its ellipsis.
    public static let title = "Diagram from Tug"

    /// The diagram list of a list of shapes: `diagram`, or `shot.<name>.diagram`.
    public static func diagrams(of list: ShapeList) -> SceneFile.Address {
        SceneFile.Address((list.shot.map { [.key("shot"), .key($0)] } ?? []) + [.key("diagram")])
    }

    /// Every name a new diagram's `id` must not meet: each list's groups and shapes' ids, and every diagram's `id`,
    /// the scene's own and each shot's.
    public static func taken(in file: SceneFile) -> Set<String> {
        var names = Set<String>()
        for list in ShapeList.all(in: file) {
            names.formUnion(list.groups(in: file))
            names.formUnion(list.shapes(in: file).compactMap { $0["id"] as? String })
            let entries = (file.value(at: diagrams(of: list)) as? [Any]) ?? []
            names.formUnion(entries.compactMap { ($0 as? [String: Any])?["id"] as? String })
        }
        return names
    }

    /// The box a figure is given in the space a shot draws in, a frame of `width` by `height` or a split's half,
    /// in that space: its center and the space less the margin on every side.
    public static func box(of shot: Breakdown.Shot?, width: Double, height: Double) -> (at: [Double], size: [Double]) {
        let half = shot.flatMap { Breakdown.half(of: $0, width: width, height: height) }
        return TugDiagrams.box(in: [half.map { Double($0.width) } ?? width, half.map { Double($0.height) } ?? height])
    }

    /// The markdown at `markdown` read for the figures it holds, each placed in the box and named against `file`.
    public static func read(_ markdown: URL, box: (at: [Double], size: [Double]), in file: SceneFile) throws -> TugDiagrams.Reading {
        let text = try String(contentsOf: markdown, encoding: .utf8)
        return TugDiagrams.read(text, at: box.at, size: box.size, taken: taken(in: file))
    }

    /// The title a figure is listed by: its own, or its form and `id` where it has none.
    public static func label(of figure: TugDiagrams.Figure) -> String {
        figure.title ?? "A \(figure.form) figure, `\(figure.id)`"
    }

    /// The line the bar shows where a file has no figure to draw, naming each fence that wrote nothing.
    public static func nothing(in reading: TugDiagrams.Reading, from markdown: URL) -> String {
        let name = markdown.lastPathComponent
        guard !reading.lines.isEmpty else { return "\(name) holds no Tug diagram, so nothing was inserted." }
        return "\(name) holds no figure Liven draws, so nothing was inserted: " + reading.lines.joined(separator: "; ") + "."
    }

    /// The edit that writes `figure` into the list a new thing goes into, named "Diagram from Tug"; the address of
    /// the diagram it writes, which the window selects; and the line to show. A shot's figure is written under the
    /// shot's own `diagram` list, its box already in the shot's space.
    public static func use(of figure: TugDiagrams.Figure, in file: SceneFile, list: ShapeList = .root) -> (Edit, SceneFile.Address, String) {
        let index = ((file.value(at: diagrams(of: list)) as? [Any]) ?? []).count
        let table = list.shot.map { shot in
            figure.toml.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
                line.hasPrefix("[[diagram") ? "[[shot.\(shot).diagram" + line.dropFirst("[[diagram".count) : String(line)
            }.joined(separator: "\n")
        } ?? figure.toml
        let edit = Edit(title) { file in
            let text = file.text
            try file.setText(text + (text.hasSuffix("\n") ? "\n" : "\n\n") + table)
        }
        let address = SceneFile.Address(diagrams(of: list).steps + [.index(index)])
        return (edit, address, "Inserted the \(figure.form) figure `\(figure.id)`.")
    }
}
