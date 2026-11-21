// What a drop writes. A prop dropped on the canvas is one use of it: a `[[shape]]` entry with `prop` and `at`, the
// drop point in the frame, appended last so it draws over everything. The prop is the scene's own copy by then
// (`Library.take`). A style dropped on the window is the edit the Style pop-up makes: `style.name`, with the scene's
// own `[style]` overrides left as they are. A template is not dropped into a scene, since two scenes' beats, groups,
// names and sizes have no rule to meet by; it is refused with a line that points at New from Template….

import Foundation
import LivenKit

public enum Dropping {
    /// What a dropped file is.
    public enum Dropped: Equatable {
        case prop(URL)
        case style(URL)
        /// Nothing a scene takes, with the line to show.
        case refused(String)
    }

    /// What the file at `file` is to a scene it is dropped on. A file in the library's `templates/` is a template.
    /// Otherwise a file with `[params]`, or one in a folder named `props`, is a prop; a file holding only a style's
    /// tables is a style; a file of bare `[[shape]]` entries is a prop; and any other scene is refused.
    public static func read(_ file: URL, library: Library?) -> Dropped {
        let name = file.lastPathComponent
        if file.pathExtension.lowercased() == SceneFiles.own {
            return .refused("\(name) is a scene, and a scene is not added to another: File ▸ New from Template… starts one from a template.")
        }
        guard file.pathExtension == "toml" else { return .refused("\(name) is not a prop or a style: each is a `.toml` file.") }
        if let library, file.standardizedFileURL.deletingLastPathComponent().path == library.folder(.templates).standardizedFileURL.path {
            return .refused("A template starts a new scene and is not added to one: File ▸ New from Template….")
        }
        guard let values = (try? SceneFile(contentsOf: file))?.values else { return .refused("\(name) does not read as a prop or a style.") }
        func prop() -> Dropped {
            do {
                _ = try PropFile(contentsOf: file)
                return .prop(file)
            } catch {
                return .refused("\(error)")
            }
        }
        if values["params"] != nil || file.deletingLastPathComponent().lastPathComponent == "props" { return prop() }
        let tables = Set(StyleSection.allCases.map(\.rawValue))
        if !tables.isDisjoint(with: values.keys), (try? Style.load(name: file.path, dir: nil, overrides: [:])) != nil { return .style(file) }
        if (try? PropFile(contentsOf: file)) != nil { return .prop(file) }
        if FolderExport.notAScene(file) == nil {
            return .refused("\(name) is a scene, and a scene is not added to another. A template starts a new one: File ▸ New from Template….")
        }
        return .refused("\(name) is not a prop or a style.")
    }

    /// How long the prop at `prop` moves, drawn alone in `scene`: nil where nothing in it moves, and otherwise
    /// until its last act is over and half a second more. It throws where the prop does not draw there.
    public static func motion(of prop: URL, in scene: URL, styles: URL?) throws -> Double? {
        let alone = try loadDrawing(prop: prop, scene: scene, styles: styles)
        return alone.isStill ? nil : alone.until
    }

    /// The edit that adds a use of the prop named `name` at a point of the frame, named "Insert Prop", and where
    /// the use will be written. `until`, `frames` and `still` are the scene as it is drawn now, as Insert takes
    /// them, and `motion` is what `motion(of:in:styles:)` says of the prop. `end` is written by Insert's rule where
    /// the file has none: nothing into a still the prop leaves one, the scene's length into a scene that moves, and
    /// into a still the prop sets moving, 4 seconds or the prop's own length where that is longer.
    public static func use(of name: String, at point: (x: Double, y: Double), in file: SceneFile, until: Double, frames: Int,
                           still: Bool, motion: Double?) -> (Edit, SceneFile.Address) {
        let count = (file.value(at: "shape") as? [Any])?.count ?? 0
        let keys: [(String, Any)] = [("prop", name), ("at", [Int(point.x.rounded()), Int(point.y.rounded())])]
        let end = still ? Inserting.end(until: max(4, motion ?? 0), frames: 2) : Inserting.end(until: until, frames: frames)
        let stays = still && motion == nil
        let edit = Edit("Insert Prop") { file in
            if !stays, file.value(at: "end") == nil { try file.set(end, at: "end") }
            try file.append(keys, to: "shape")
        }
        return (edit, SceneFile.Address([.key("shape"), .index(count)]))
    }

    /// The edit a dropped style makes: the Style pop-up's, naming the style by its bare name where it is in the
    /// styles folder and by a path where it is not.
    public static func style(_ style: URL, in scene: URL, styles: URL?) -> Edit {
        Styling.choose(Styling.reference(to: style, from: scene, styles: styles))
    }
}
